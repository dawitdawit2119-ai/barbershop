package com.barbershop.queue;

import com.barbershop.domain.Customer;
import com.barbershop.domain.WalkinQueue;
import com.barbershop.repository.CustomerRepository;
import com.barbershop.repository.WalkinQueueRepository;
import com.barbershop.service.QueueService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;

import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicInteger;

import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest(properties = {
        "spring.autoconfigure.exclude=org.springframework.boot.autoconfigure.data.redis.RedisAutoConfiguration"
})
@Testcontainers(disabledWithoutDocker = true)
class QueueCorrectnessIntegrationTest {

    private static final UUID BRANCH_ID = UUID.fromString("22222222-2222-2222-2222-222222222222");
    private static final UUID BARBER_ID = UUID.fromString("44444444-4444-4444-4444-111111111111");

    @Container
    static PostgreSQLContainer<?> postgres = new PostgreSQLContainer<>("postgres:16-alpine")
            .withDatabaseName("barbershop_queue_test")
            .withUsername("test")
            .withPassword("test");

    @DynamicPropertySource
    static void configureProperties(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", postgres::getJdbcUrl);
        registry.add("spring.datasource.username", postgres::getUsername);
        registry.add("spring.datasource.password", postgres::getPassword);
        registry.add("spring.data.redis.host", () -> "localhost");
        registry.add("spring.data.redis.port", () -> "6379");
    }

    @Autowired private QueueService queueService;
    @Autowired private WalkinQueueRepository queueRepository;
    @Autowired private CustomerRepository customerRepository;

    @Test
    void concurrentJoinsAllocateUniqueQueueNumbers() throws Exception {
        int threads = 20;
        ExecutorService executor = Executors.newFixedThreadPool(10);
        CountDownLatch start = new CountDownLatch(1);
        CountDownLatch done = new CountDownLatch(threads);
        AtomicInteger successes = new AtomicInteger();
        List<Integer> numbers = new ArrayList<>();

        for (int i = 0; i < threads; i++) {
            final int idx = i;
            executor.submit(() -> {
                try {
                    start.await();
                    WalkinQueue item = queueService.joinQueue(
                            BRANCH_ID, null, "Guest " + idx, uniquePhone(idx), 25, 0);
                    synchronized (numbers) {
                        numbers.add(item.getQueueNumber());
                    }
                    successes.incrementAndGet();
                } catch (Exception ignored) {
                } finally {
                    done.countDown();
                }
            });
        }

        start.countDown();
        assertTrue(done.await(90, TimeUnit.SECONDS));
        executor.shutdown();

        assertEquals(threads, successes.get());
        assertEquals(threads, numbers.stream().distinct().count());
    }

    @Test
    void twoStaffCannotSeatAndCancelWithoutConflict() {
        WalkinQueue item = queueService.joinQueue(
                BRANCH_ID, BARBER_ID, "Dual Staff", uniquePhone(900), 25, 0);
        Long version = item.getVersion();

        WalkinQueue seated = queueService.updateStatus(item.getId(), "IN_CHAIR", version);
        assertEquals("IN_CHAIR", seated.getStatus());

        assertThrows(IllegalStateException.class, () ->
                queueService.updateStatus(item.getId(), "CANCELLED", version));
    }

    @Test
    void customerCanLeaveWhileNotified() {
        WalkinQueue item = queueService.joinQueue(
                BRANCH_ID, null, "Leave Notified", uniquePhone(901), 25, 0);
        Customer customer = item.getCustomer();
        queueService.updateStatus(item.getId(), "NOTIFIED", item.getVersion());

        WalkinQueue left = queueService.leaveQueueAsCustomer(
                item.getId(), customer.getId(), "CUSTOMER");
        assertEquals("CANCELLED", left.getStatus());
    }

    @Test
    void customerCannotLeaveWhileInChair() {
        WalkinQueue item = queueService.joinQueue(
                BRANCH_ID, BARBER_ID, "Seated", uniquePhone(902), 25, 0);
        queueService.updateStatus(item.getId(), "IN_CHAIR", item.getVersion());

        assertThrows(IllegalStateException.class, () ->
                queueService.leaveQueueAsCustomer(item.getId(), item.getCustomer().getId(), "CUSTOMER"));
    }

    @Test
    void missedNotificationIsAutoSkipped() {
        WalkinQueue item = queueService.joinQueue(
                BRANCH_ID, null, "Miss Notify", uniquePhone(903), 25, 0);
        WalkinQueue notified = queueService.updateStatus(item.getId(), "NOTIFIED", item.getVersion());
        notified.setNotifyExpiresAt(java.time.ZonedDateTime.now().minusMinutes(1));
        queueRepository.save(notified);

        int skipped = queueService.expireMissedNotifications();
        assertTrue(skipped >= 1);
        assertEquals("SKIPPED", queueRepository.findById(item.getId()).orElseThrow().getStatus());
    }

    @Test
    void priorityOrdersAheadOfLowerQueueNumbers() {
        WalkinQueue low = queueService.joinQueue(
                BRANCH_ID, null, "Low", uniquePhone(904), 25, 0);
        WalkinQueue high = queueService.joinQueue(
                BRANCH_ID, null, "VIP", uniquePhone(905), 25, 10);

        List<WalkinQueue> active = queueService.getActiveQueue(BRANCH_ID);
        int highIdx = indexOf(active, high.getId());
        int lowIdx = indexOf(active, low.getId());
        assertTrue(highIdx < lowIdx, "Higher priority should appear before lower priority");
    }

    @Test
    void snapshotWorksWithoutRedis() {
        queueService.joinQueue(BRANCH_ID, null, "Snap", uniquePhone(906), 25, 0);
        QueueSnapshotDto snapshot = queueService.getAuthoritativeSnapshot(BRANCH_ID);
        assertNotNull(snapshot);
        assertTrue(snapshot.getCount() >= 1);
        assertFalse(snapshot.getItems().isEmpty());
    }

    @Test
    void barberUnavailableClearsPreferredAssignment() {
        WalkinQueue item = queueService.joinQueue(
                BRANCH_ID, BARBER_ID, "Pref Barber", uniquePhone(907), 25, 0);
        assertNotNull(item.getBarber());

        queueService.onBarberAvailabilityChanged(BARBER_ID, false);
        WalkinQueue refreshed = queueRepository.findById(item.getId()).orElseThrow();
        assertNull(refreshed.getBarber());
    }

    private int indexOf(List<WalkinQueue> active, UUID id) {
        for (int i = 0; i < active.size(); i++) {
            if (active.get(i).getId().equals(id)) {
                return i;
            }
        }
        return -1;
    }

    private String uniquePhone(int seed) {
        return "+2519" + String.format("%08d", Math.abs((System.nanoTime() + seed) % 100_000_000L));
    }
}
