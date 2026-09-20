package com.barbershop.organization;

import com.barbershop.domain.*;
import com.barbershop.identity.User;
import com.barbershop.identity.UserRepository;
import com.barbershop.repository.*;
import com.barbershop.security.AuthenticatedUser;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;

import java.math.BigDecimal;
import java.time.ZonedDateTime;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertThrows;

@SpringBootTest(properties = {
        "spring.autoconfigure.exclude=org.springframework.boot.autoconfigure.data.redis.RedisAutoConfiguration"
})
@Testcontainers(disabledWithoutDocker = true)
class TenantIsolationIntegrationTest {

    @Container
    static PostgreSQLContainer<?> postgres = new PostgreSQLContainer<>("postgres:16-alpine")
            .withDatabaseName("barbershop_test")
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

    @Autowired
    private TenantAccessService tenantAccessService;

    @Autowired
    private OrganizationRepository organizationRepository;

    @Autowired
    private BranchRepository branchRepository;

    @Autowired
    private BarberRepository barberRepository;

    @Autowired
    private ServiceRepository serviceRepository;

    @Autowired
    private CustomerRepository customerRepository;

    @Autowired
    private AppointmentRepository appointmentRepository;

    @Autowired
    private UserRepository userRepository;

    @Autowired
    private PasswordEncoder passwordEncoder;

    private UUID orgAAppointmentId;
    private AuthenticatedUser orgBUser;

    @BeforeEach
    void seed() {
        Organization orgA = organizationRepository.save(Organization.builder().name("Org A").build());
        Organization orgB = organizationRepository.save(Organization.builder().name("Org B").build());

        Branch branchA = branchRepository.save(Branch.builder()
                .organization(orgA).name("Branch A").area("Bole").locationCity("Addis").chairsCount(4).isActive(true).build());
        Branch branchB = branchRepository.save(Branch.builder()
                .organization(orgB).name("Branch B").area("Piassa").locationCity("Addis").chairsCount(3).isActive(true).build());

        Barber barberA = barberRepository.save(Barber.builder()
                .branch(branchA).fullName("Barber A").compensationType("COMMISSION").build());
        barberRepository.save(Barber.builder()
                .branch(branchB).fullName("Barber B").compensationType("COMMISSION").build());

        ServiceEntity serviceA = serviceRepository.save(ServiceEntity.builder()
                .branch(branchA).name("Fade").durationMinutes(30).priceEtb(new BigDecimal("200")).build());

        Customer customer = customerRepository.save(Customer.builder()
                .fullName("Customer").phone("+251900000001").totalVisits(0).build());

        Appointment appointment = appointmentRepository.save(Appointment.builder()
                .branch(branchA)
                .barber(barberA)
                .customer(customer)
                .service(serviceA)
                .startTime(ZonedDateTime.now().plusHours(1))
                .endTime(ZonedDateTime.now().plusHours(2))
                .status("BOOKED")
                .build());
        orgAAppointmentId = appointment.getId();

        User userB = userRepository.save(User.builder()
                .organization(orgB)
                .branch(branchB)
                .email("admin-b@" + UUID.randomUUID() + ".test")
                .passwordHash(passwordEncoder.encode("password"))
                .role("ADMIN")
                .isActive(true)
                .emailVerified(true)
                .phoneVerified(false)
                .build());

        orgBUser = new AuthenticatedUser(
                userB.getId(), userB.getEmail(), userB.getRole(),
                orgB.getId(), branchB.getId(), null, true);
    }

    @Test
    void requireAppointmentAccess_rejectsCrossOrganizationAccess() {
        assertThrows(AccessDeniedException.class, () ->
                tenantAccessService.requireAppointmentAccess(orgBUser, orgAAppointmentId));
    }
}
