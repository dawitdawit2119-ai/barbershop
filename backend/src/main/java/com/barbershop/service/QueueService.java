package com.barbershop.service;

import com.barbershop.domain.Barber;
import com.barbershop.domain.Branch;
import com.barbershop.domain.BranchQueueCounter;
import com.barbershop.domain.Customer;
import com.barbershop.domain.WalkinQueue;
import com.barbershop.notification.NotificationDispatchService;
import com.barbershop.queue.QueueEtaCalculator;
import com.barbershop.queue.QueueSnapshotDto;
import com.barbershop.repository.AppointmentRepository;
import com.barbershop.repository.BarberRepository;
import com.barbershop.repository.BranchQueueCounterRepository;
import com.barbershop.repository.BranchRepository;
import com.barbershop.repository.CustomerRepository;
import com.barbershop.repository.WalkinQueueRepository;
import com.barbershop.settings.SettingsService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.dao.OptimisticLockingFailureException;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

import java.time.ZonedDateTime;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

@Service
@RequiredArgsConstructor
@Slf4j
public class QueueService {

    private static final List<String> ACTIVE = List.of("WAITING", "NOTIFIED", "IN_CHAIR");
    private static final Set<String> TERMINAL = Set.of("COMPLETED", "CANCELLED", "SKIPPED");

    private static final Map<String, Set<String>> TRANSITIONS = Map.of(
            "WAITING", Set.of("NOTIFIED", "IN_CHAIR", "CANCELLED", "SKIPPED"),
            "NOTIFIED", Set.of("IN_CHAIR", "WAITING", "CANCELLED", "SKIPPED"),
            "IN_CHAIR", Set.of("COMPLETED", "SKIPPED", "CANCELLED")
    );

    private final WalkinQueueRepository queueRepository;
    private final BranchRepository branchRepository;
    private final BarberRepository barberRepository;
    private final CustomerRepository customerRepository;
    private final BranchQueueCounterRepository counterRepository;
    private final AppointmentRepository appointmentRepository;
    private final SimpMessagingTemplate messagingTemplate;
    private final RedisLiveShopCache redisLiveShopCache;
    private final QueueEtaCalculator queueEtaCalculator;
    private final NotificationDispatchService notificationDispatchService;
    private final SettingsService settingsService;
    private final com.barbershop.marketing.MarketingAutomationService marketingAutomationService;

    @Transactional
    public WalkinQueue joinQueue(UUID branchId, UUID barberId, String name, String phone,
                                 Integer serviceDurationMinutes) {
        return joinQueue(branchId, barberId, name, phone, serviceDurationMinutes, 0);
    }

    @Transactional
    public WalkinQueue joinQueue(UUID branchId, UUID barberId, String name, String phone,
                                 Integer serviceDurationMinutes, int priority) {
        Branch branch = branchRepository.findById(branchId)
                .orElseThrow(() -> new IllegalArgumentException("Branch not found"));

        String normalizedPhone = normalizePhone(phone);
        List<WalkinQueue> activeAtBranch = getActiveQueue(branchId);
        for (WalkinQueue active : activeAtBranch) {
            if (normalizePhone(active.getCustomerPhone()).equals(normalizedPhone)) {
                throw new IllegalStateException("You are already in the queue at this branch");
            }
        }

        Barber barber = null;
        if (barberId != null) {
            barber = barberRepository.findById(barberId)
                    .orElseThrow(() -> new IllegalArgumentException("Barber not found"));
            if (barber.getBranch() == null || !branchId.equals(barber.getBranch().getId())) {
                throw new IllegalArgumentException("Barber does not belong to this branch");
            }
            if (!Boolean.TRUE.equals(barber.getIsAvailable())) {
                throw new IllegalStateException("Selected barber is currently unavailable");
            }
        }

        int nextQueueNum = allocateQueueNumber(branchId);
        int serviceMinutes = serviceDurationMinutes != null && serviceDurationMinutes > 0
                ? serviceDurationMinutes : 25;
        int estimatedWait = queueEtaCalculator.calculateWaitForNewEntry(
                activeAtBranch, barberId, serviceMinutes);

        Customer customer = customerRepository.findByPhone(phone)
                .orElse(null);
        boolean created = false;
        if (customer == null) {
            customer = customerRepository.save(Customer.builder()
                    .fullName(name)
                    .phone(phone)
                    .totalVisits(0)
                    .build());
            created = true;
        }

        WalkinQueue queueItem = WalkinQueue.builder()
                .branch(branch)
                .barber(barber)
                .customer(customer)
                .customerName(name)
                .customerPhone(phone)
                .queueNumber(nextQueueNum)
                .priority(Math.max(0, priority))
                .status("WAITING")
                .estimatedWaitMinutes(estimatedWait)
                .serviceDurationMinutes(serviceMinutes)
                .checkedInAt(ZonedDateTime.now())
                .build();

        try {
            WalkinQueue saved = queueRepository.saveAndFlush(queueItem);
            if (created) {
                marketingAutomationService.fire(com.barbershop.marketing.MarketingEvent.of(
                        "NEW_CUSTOMER",
                        branch.getOrganization().getId(),
                        customer.getId(),
                        branchId,
                        null,
                        barberId,
                        null,
                        0
                ));
            }
            publishAuthoritativeSnapshot(branchId);
            return saved;
        } catch (DataIntegrityViolationException ex) {
            throw new IllegalStateException("You are already in the queue at this branch", ex);
        }
    }

    @Transactional
    public WalkinQueue joinQueue(UUID branchId, UUID barberId, String name, String phone) {
        return joinQueue(branchId, barberId, name, phone, null, 0);
    }

    @Transactional
    public WalkinQueue updateStatus(UUID queueId, String newStatus) {
        return updateStatus(queueId, newStatus, null);
    }

    /**
     * @param expectedVersion optional optimistic-lock token from the client snapshot
     */
    @Transactional
    public WalkinQueue updateStatus(UUID queueId, String newStatus, Long expectedVersion) {
        WalkinQueue item = queueRepository.findById(queueId)
                .orElseThrow(() -> new IllegalArgumentException("Queue item not found"));

        if (expectedVersion != null && item.getVersion() != null
                && !expectedVersion.equals(item.getVersion())) {
            throw new IllegalStateException(
                    "Queue ticket was updated by another staff member. Refresh and try again.");
        }

        String previousStatus = item.getStatus();
        assertTransition(previousStatus, newStatus);

        if ("IN_CHAIR".equals(newStatus)) {
            assertBarberCanSeatWalkIn(item);
        }

        item.setStatus(newStatus);
        if ("NOTIFIED".equals(newStatus) && !"NOTIFIED".equals(previousStatus)) {
            UUID orgId = item.getBranch().getOrganization() != null
                    ? item.getBranch().getOrganization().getId() : null;
            int missMinutes = orgId != null
                    ? settingsService.getQueueNotifyMissMinutes(orgId) : 5;
            item.setNotifiedAt(ZonedDateTime.now());
            item.setNotifyExpiresAt(ZonedDateTime.now().plusMinutes(missMinutes));
        }
        if (!"NOTIFIED".equals(newStatus)) {
            item.setNotifyExpiresAt(null);
        }

        try {
            WalkinQueue saved = queueRepository.saveAndFlush(item);
            publishAuthoritativeSnapshot(item.getBranch().getId());

            if ("NOTIFIED".equals(newStatus) && !"NOTIFIED".equals(previousStatus)) {
                notificationDispatchService.sendQueueNext(
                        item.getCustomerPhone(),
                        "You are next in line at " + item.getBranch().getName()
                                + ". Please proceed to your chair within "
                                + (item.getNotifyExpiresAt() != null
                                ? settingsService.getQueueNotifyMissMinutes(
                                item.getBranch().getOrganization().getId())
                                : 5)
                                + " minutes.",
                        item.getCustomer() != null ? item.getCustomer().getId() : null
                );
            }
            return saved;
        } catch (OptimisticLockingFailureException ex) {
            throw new IllegalStateException(
                    "Queue ticket was updated by another staff member. Refresh and try again.", ex);
        }
    }

    /**
     * Customer self-service leave. Staff may cancel via this path.
     * Customers cannot leave once already seated (IN_CHAIR).
     */
    @Transactional
    public WalkinQueue leaveQueueAsCustomer(UUID queueId, UUID customerId, String role) {
        WalkinQueue item = queueRepository.findById(queueId)
                .orElseThrow(() -> new IllegalArgumentException("Queue item not found"));

        boolean staff = role != null && List.of(
                "ADMIN", "OWNER", "RECEPTIONIST", "BRANCH_MANAGER", "CASHIER", "BARBER"
        ).contains(role);

        if (!staff) {
            if (customerId == null) {
                throw new IllegalArgumentException("Customer account required to leave the queue");
            }
            boolean ownsByCustomer = item.getCustomer() != null && customerId.equals(item.getCustomer().getId());
            if (!ownsByCustomer) {
                throw new IllegalArgumentException("You can only leave your own queue ticket");
            }
            if ("IN_CHAIR".equals(item.getStatus())) {
                throw new IllegalStateException(
                        "You are already seated. Ask the front desk if you need to leave.");
            }
        }

        if (TERMINAL.contains(item.getStatus())) {
            return item;
        }
        return updateStatus(queueId, "CANCELLED", item.getVersion());
    }

    @Transactional(readOnly = true)
    public List<WalkinQueue> getActiveQueue(UUID branchId) {
        return queueRepository.findByBranchIdAndStatusInOrderByPriorityDescQueueNumberAsc(branchId, ACTIVE);
    }

    /**
     * Authoritative snapshot from Postgres (optionally warmed into Redis).
     */
    @Transactional(readOnly = true)
    public QueueSnapshotDto getAuthoritativeSnapshot(UUID branchId) {
        return buildSnapshotFromPostgres(branchId, redisLiveShopCache.nextSequence(branchId));
    }

    /**
     * Prefer Redis snapshot; on miss / Redis down rebuild from Postgres.
     */
    @Transactional(readOnly = true)
    public QueueSnapshotDto getSnapshot(UUID branchId) {
        return redisLiveShopCache.getOrRebuild(branchId,
                () -> buildSnapshotFromPostgres(branchId, redisLiveShopCache.nextSequence(branchId)));
    }

    @Transactional
    public int expireMissedNotifications() {
        List<WalkinQueue> missed = queueRepository.findMissedNotifications(ZonedDateTime.now());
        int count = 0;
        for (WalkinQueue item : missed) {
            item.setStatus("SKIPPED");
            item.setNotifyExpiresAt(null);
            queueRepository.save(item);
            publishAuthoritativeSnapshot(item.getBranch().getId());
            count++;
            log.info("Skipped queue ticket {} — customer missed notification window", item.getId());
        }
        return count;
    }

    /**
     * When a barber goes offline, clear preferred-barber on waiting/notified tickets
     * so they can be served by anyone, then rebuild ETA + cache.
     */
    @Transactional
    public void onBarberAvailabilityChanged(UUID barberId, boolean available) {
        Barber barber = barberRepository.findById(barberId)
                .orElseThrow(() -> new IllegalArgumentException("Barber not found"));
        UUID branchId = barber.getBranch().getId();
        if (!available) {
            List<WalkinQueue> assigned = queueRepository
                    .findByBarberIdAndStatusInOrderByQueueNumberAsc(
                            barberId, List.of("WAITING", "NOTIFIED"));
            for (WalkinQueue item : assigned) {
                item.setBarber(null);
            }
            queueRepository.saveAll(assigned);
        }
        publishAuthoritativeSnapshot(branchId);
    }

    @Transactional
    public int rebuildAllActiveCaches() {
        List<UUID> branchIds = queueRepository.findDistinctActiveBranchIds();
        for (UUID branchId : branchIds) {
            publishAuthoritativeSnapshot(branchId);
        }
        return branchIds.size();
    }

    private void publishAuthoritativeSnapshot(UUID branchId) {
        List<WalkinQueue> active = getActiveQueue(branchId);
        queueEtaCalculator.applyRecalculatedEtas(active);
        queueRepository.saveAll(active);

        long sequence = redisLiveShopCache.nextSequence(branchId);
        QueueSnapshotDto snapshot = buildSnapshot(branchId, sequence, active);

        // Cache + WS only after Postgres commit so clients never see rolled-back state.
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override
                public void afterCommit() {
                    redisLiveShopCache.putSnapshot(snapshot);
                    messagingTemplate.convertAndSend("/topic/shop/" + branchId + "/queue", snapshot);
                }
            });
        } else {
            redisLiveShopCache.putSnapshot(snapshot);
            messagingTemplate.convertAndSend("/topic/shop/" + branchId + "/queue", snapshot);
        }
    }

    private QueueSnapshotDto buildSnapshotFromPostgres(UUID branchId, long sequence) {
        return buildSnapshot(branchId, sequence, getActiveQueue(branchId));
    }

    private QueueSnapshotDto buildSnapshot(UUID branchId, long sequence, List<WalkinQueue> active) {
        return QueueSnapshotDto.builder()
                .branchId(branchId)
                .sequence(sequence)
                .updatedAt(ZonedDateTime.now().toString())
                .count(active.size())
                .items(active.stream().map(QueueSnapshotDto.QueueUpdateItem::from).toList())
                .build();
    }

    private int allocateQueueNumber(UUID branchId) {
        var locked = counterRepository.findByIdForUpdate(branchId);
        if (locked.isEmpty()) {
            try {
                Integer max = queueRepository.findMaxQueueNumberByBranchId(branchId);
                counterRepository.saveAndFlush(BranchQueueCounter.builder()
                        .branchId(branchId)
                        .nextNumber(max == null ? 1 : max + 1)
                        .build());
            } catch (DataIntegrityViolationException ignored) {
                // Another transaction created the counter row first.
            }
            locked = counterRepository.findByIdForUpdate(branchId);
        }
        BranchQueueCounter counter = locked.orElseThrow(() ->
                new IllegalStateException("Failed to allocate queue number for branch"));
        int assigned = counter.getNextNumber();
        counter.setNextNumber(assigned + 1);
        counterRepository.save(counter);
        return assigned;
    }

    private void assertTransition(String from, String to) {
        if (from == null || to == null) {
            throw new IllegalArgumentException("Status is required");
        }
        if (from.equals(to)) {
            return;
        }
        if (TERMINAL.contains(from)) {
            throw new IllegalStateException("Cannot update queue ticket in status: " + from);
        }
        Set<String> allowed = TRANSITIONS.get(from);
        if (allowed == null || !allowed.contains(to)) {
            throw new IllegalStateException("Invalid queue transition " + from + " → " + to);
        }
    }

    /**
     * Appointments win the chair: refuse to seat a walk-in if the barber has an
     * upcoming BOOKED/ARRIVED appointment starting within the hold window.
     */
    private void assertBarberCanSeatWalkIn(WalkinQueue item) {
        Barber barber = item.getBarber();
        if (barber == null) {
            return;
        }
        if (!Boolean.TRUE.equals(barber.getIsAvailable())) {
            throw new IllegalStateException("Barber is unavailable — reassign before seating");
        }
        UUID orgId = item.getBranch().getOrganization().getId();
        int holdMinutes = settingsService.getAppointmentChairHoldMinutes(orgId);
        ZonedDateTime now = ZonedDateTime.now();
        ZonedDateTime holdUntil = now.plusMinutes(holdMinutes);

        boolean appointmentOwnsChair = appointmentRepository
                .findByBarberIdAndStartTimeBetween(barber.getId(), now.minusMinutes(5), holdUntil)
                .stream()
                .anyMatch(a -> Set.of("BOOKED", "ARRIVED", "IN_SERVICE", "PENDING_PAYMENT")
                        .contains(a.getStatus()));
        if (appointmentOwnsChair) {
            throw new IllegalStateException(
                    "Barber has an appointment starting soon — appointments take priority over walk-ins");
        }
    }

    private static String normalizePhone(String phone) {
        return phone == null ? "" : phone.trim().toLowerCase();
    }
}
