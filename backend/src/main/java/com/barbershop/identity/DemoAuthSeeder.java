package com.barbershop.identity;

import com.barbershop.domain.Branch;
import com.barbershop.domain.Customer;
import com.barbershop.domain.Organization;
import com.barbershop.repository.BranchRepository;
import com.barbershop.repository.CustomerRepository;
import com.barbershop.repository.OrganizationRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.boot.context.event.ApplicationReadyEvent;
import org.springframework.context.event.EventListener;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.util.Map;
import java.util.Optional;

/**
 * Seeds the demo login accounts documented in the README.
 * <p>
 * Only active when {@code demo.seed-enabled=true} (default for local/dev, forced off by
 * {@code application-prod.yml}) so production never receives well-known credentials.
 */
@Component
@ConditionalOnProperty(prefix = "demo", name = "seed-enabled", havingValue = "true")
@RequiredArgsConstructor
@Slf4j
public class DemoAuthSeeder {

    private static final String DEMO_PASSWORD = "password123";

    private final UserRepository userRepository;
    private final OrganizationRepository organizationRepository;
    private final BranchRepository branchRepository;
    private final CustomerRepository customerRepository;
    private final PasswordEncoder passwordEncoder;

    private static final Map<String, DemoAccount> DEMO_ACCOUNTS = Map.ofEntries(
            Map.entry("owner@kemekem.et", new DemoAccount("OWNER", "88888888-8888-8888-8888-222222222222", true, false)),
            Map.entry("owner@barbershop.et", new DemoAccount("OWNER", "88888888-8888-8888-8888-222222222223", true, false)),
            Map.entry("admin@kemekem.et", new DemoAccount("ADMIN", "88888888-8888-8888-8888-111111111111", true, false)),
            Map.entry("admin@barbershop.et", new DemoAccount("ADMIN", "88888888-8888-8888-8888-111111111112", true, false)),
            Map.entry("dawit@kemekem.et", new DemoAccount("BARBER", "88888888-8888-8888-8888-333333333333", true, true)),
            Map.entry("barber@barbershop.et", new DemoAccount("BARBER", "88888888-8888-8888-8888-333333333334", true, true)),
            Map.entry("reception@kemekem.et", new DemoAccount("RECEPTIONIST", "88888888-8888-8888-8888-555555555555", true, true)),
            Map.entry("cashier@kemekem.et", new DemoAccount("CASHIER", "88888888-8888-8888-8888-666666666666", true, true)),
            Map.entry("manager@kemekem.et", new DemoAccount("BRANCH_MANAGER", "88888888-8888-8888-8888-777777777777", true, true)),
            Map.entry("inventory@kemekem.et", new DemoAccount("INVENTORY_MANAGER", "88888888-8888-8888-8888-999999999999", true, true)),
            Map.entry("samuel@customer.et", new DemoAccount("CUSTOMER", "88888888-8888-8888-8888-444444444444", false, false)),
            Map.entry("customer@barbershop.et", new DemoAccount("CUSTOMER", "88888888-8888-8888-8888-444444444445", false, false)),
            Map.entry("superadmin@barbershop.et", new DemoAccount("SUPER_ADMIN", "99999999-9999-9999-9999-111111111111", false, false))
    );

    @EventListener(ApplicationReadyEvent.class)
    @Transactional
    public void seedDemoUsers() {
        String hashedPassword = passwordEncoder.encode(DEMO_PASSWORD);
        Organization org = organizationRepository.findAll().stream().findFirst().orElse(null);
        Branch boleBranch = branchRepository.findAll().stream()
                .filter(b -> "Bole".equals(b.getArea()))
                .findFirst()
                .orElse(null);

        for (Map.Entry<String, DemoAccount> entry : DEMO_ACCOUNTS.entrySet()) {
            String email = entry.getKey();
            DemoAccount account = entry.getValue();

            Optional<User> existing = userRepository.findByEmail(email);
            User user = existing.orElseGet(() -> User.builder()
                    .id(java.util.UUID.fromString(account.id()))
                    .email(email)
                    .role(account.role())
                    .isActive(true)
                    .build());

            user.setPasswordHash(hashedPassword);
            user.setRole(account.role());
            user.setIsActive(true);

            if ("SUPER_ADMIN".equals(account.role())) {
                user.setOrganization(null);
                user.setBranch(null);
            } else if (account.withOrg() && org != null) {
                user.setOrganization(org);
            }
            if (account.withBranch() && boleBranch != null) {
                user.setBranch(boleBranch);
            }
            if ("CUSTOMER".equals(account.role())) {
                customerRepository.findById(java.util.UUID.fromString("77777777-7777-7777-7777-111111111111"))
                        .ifPresent(user::setCustomer);
            }

            userRepository.save(user);
        }

        log.info("Demo auth accounts ready ({} accounts). See README for the demo password.", DEMO_ACCOUNTS.size());
    }

    private record DemoAccount(String role, String id, boolean withOrg, boolean withBranch) {}
}
