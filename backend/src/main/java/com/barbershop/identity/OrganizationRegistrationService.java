package com.barbershop.identity;

import com.barbershop.domain.*;
import com.barbershop.repository.*;
import com.barbershop.service.SaasSubscriptionService;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class OrganizationRegistrationService {

    private final OrganizationRepository organizationRepository;
    private final BranchRepository branchRepository;
    private final UserRepository userRepository;
    private final CustomerRepository customerRepository;
    private final ServiceRepository serviceRepository;
    private final PasswordEncoder passwordEncoder;
    private final AuthService authService;
    private final EmailVerificationService emailVerificationService;
    private final SaasSubscriptionService saasSubscriptionService;

    @Data
    @Builder
    public static class ShopRegisterRequest {
        private String organizationName;
        private String branchName;
        private String area;
        private String ownerEmail;
        private String ownerPassword;
    }

    @Data
    @Builder
    public static class CustomerRegisterRequest {
        private String fullName;
        private String phone;
        private String email;
        private String password;
    }

    @Data
    @Builder
    public static class CreatedOrganization {
        private UUID organizationId;
        private UUID branchId;
        private String ownerEmail;
    }

    @Transactional
    public CreatedOrganization createOrganization(ShopRegisterRequest request, UUID planId) {
        if (userRepository.findByEmail(request.getOwnerEmail().trim().toLowerCase()).isPresent()) {
            throw new IllegalStateException("Email already registered");
        }

        Organization org = organizationRepository.save(Organization.builder()
                .name(request.getOrganizationName())
                .build());

        Branch branch = branchRepository.save(Branch.builder()
                .organization(org)
                .name(request.getBranchName())
                .locationCity("Addis Ababa")
                .area(request.getArea())
                .chairsCount(4)
                .isActive(true)
                .latitude(new BigDecimal("9.0100"))
                .longitude(new BigDecimal("38.7600"))
                .build());

        userRepository.save(User.builder()
                .organization(org)
                .branch(branch)
                .email(request.getOwnerEmail().trim().toLowerCase())
                .passwordHash(passwordEncoder.encode(request.getOwnerPassword()))
                .role("OWNER")
                .isActive(true)
                .build());

        serviceRepository.save(ServiceEntity.builder()
                .branch(branch)
                .name("Standard Haircut")
                .description("Classic cut with lineup")
                .durationMinutes(30)
                .priceEtb(new BigDecimal("400"))
                .build());

        saasSubscriptionService.assignTrialPlan(org.getId());
        if (planId != null) {
            saasSubscriptionService.adminAssignPlan(org.getId(), planId);
        }

        return CreatedOrganization.builder()
                .organizationId(org.getId())
                .branchId(branch.getId())
                .ownerEmail(request.getOwnerEmail().trim().toLowerCase())
                .build();
    }

    @Transactional
    public AuthService.AuthResponse registerShop(ShopRegisterRequest request) {
        createOrganization(request, null);
        return authService.login(request.getOwnerEmail(), request.getOwnerPassword());
    }

    @Transactional
    public AuthService.AuthResponse registerCustomer(CustomerRegisterRequest request) {
        if (userRepository.findByEmail(request.getEmail()).isPresent()) {
            throw new IllegalStateException("Email already registered");
        }

        Customer customer = customerRepository.findByPhone(request.getPhone())
                .orElseGet(() -> customerRepository.save(Customer.builder()
                        .fullName(request.getFullName())
                        .phone(request.getPhone())
                        .totalVisits(0)
                        .build()));

        User user = userRepository.save(User.builder()
                .customer(customer)
                .email(request.getEmail())
                .passwordHash(passwordEncoder.encode(request.getPassword()))
                .role("CUSTOMER")
                .isActive(true)
                .emailVerified(false)
                .phoneVerified(false)
                .build());
        emailVerificationService.sendVerificationEmail(user);

        return authService.login(request.getEmail(), request.getPassword());
    }
}
