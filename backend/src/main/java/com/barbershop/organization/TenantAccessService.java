package com.barbershop.organization;

import com.barbershop.domain.Appointment;
import com.barbershop.domain.Barber;
import com.barbershop.domain.Branch;
import com.barbershop.domain.Customer;
import com.barbershop.domain.ServiceEntity;
import com.barbershop.domain.WalkinQueue;
import com.barbershop.identity.User;
import com.barbershop.identity.UserRepository;
import com.barbershop.repository.AppointmentRepository;
import com.barbershop.repository.BarberRepository;
import com.barbershop.repository.BranchRepository;
import com.barbershop.repository.CustomerRepository;
import com.barbershop.repository.ServiceRepository;
import com.barbershop.repository.WalkinQueueRepository;
import com.barbershop.security.AuthenticatedUser;
import com.barbershop.security.TenantContext;
import lombok.RequiredArgsConstructor;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.UUID;

@Service
@RequiredArgsConstructor
public class TenantAccessService {

    private final UserRepository userRepository;
    private final BranchRepository branchRepository;
    private final BarberRepository barberRepository;
    private final ServiceRepository serviceRepository;
    private final AppointmentRepository appointmentRepository;
    private final CustomerRepository customerRepository;
    private final WalkinQueueRepository walkinQueueRepository;

    @Transactional(readOnly = true)
    public User requireOrganizationStaff(AuthenticatedUser authUser) {
        User user = userRepository.findById(authUser.getUserId())
                .orElseThrow(() -> new AccessDeniedException("User not found"));
        if (user.getOrganization() == null) {
            throw new AccessDeniedException("Organization context required");
        }
        if (!Boolean.TRUE.equals(user.getIsActive())) {
            throw new AccessDeniedException("Account is suspended or inactive");
        }
        return user;
    }

    @Transactional(readOnly = true)
    public UUID requireOrganizationId(AuthenticatedUser authUser) {
        if (authUser == null) {
            throw new AccessDeniedException("Authentication required");
        }
        if ("CUSTOMER".equals(authUser.getRole())) {
            throw new AccessDeniedException("Organization context required");
        }
        User user = requireOrganizationStaff(authUser);
        UUID orgId = user.getOrganization().getId();
        UUID contextOrgId = TenantContext.getTenantId();
        if (contextOrgId != null && !contextOrgId.equals(orgId)) {
            throw new AccessDeniedException("Organization context mismatch");
        }
        return orgId;
    }

    @Transactional(readOnly = true)
    public Branch requireBranchInOrganization(UUID organizationId, UUID branchId) {
        Branch branch = branchRepository.findById(branchId)
                .orElseThrow(() -> new IllegalArgumentException("Branch not found"));
        if (branch.getOrganization() == null || !branch.getOrganization().getId().equals(organizationId)) {
            throw new AccessDeniedException("Branch does not belong to your organization");
        }
        return branch;
    }

    @Transactional(readOnly = true)
    public Branch requireBranchAccess(AuthenticatedUser authUser, UUID branchId) {
        UUID orgId = requireOrganizationId(authUser);
        Branch branch = requireBranchInOrganization(orgId, branchId);
        User user = requireOrganizationStaff(authUser);
        if (user.getBranch() != null && isBranchScopedRole(user.getRole())
                && !user.getBranch().getId().equals(branch.getId())) {
            throw new AccessDeniedException("Branch access denied");
        }
        return branch;
    }

    @Transactional(readOnly = true)
    public Barber requireBarberInOrganization(UUID organizationId, UUID barberId) {
        Barber barber = barberRepository.findById(barberId)
                .orElseThrow(() -> new IllegalArgumentException("Barber not found"));
        if (barber.getBranch() == null
                || barber.getBranch().getOrganization() == null
                || !barber.getBranch().getOrganization().getId().equals(organizationId)) {
            throw new AccessDeniedException("Barber does not belong to your organization");
        }
        return barber;
    }

    @Transactional(readOnly = true)
    public Barber requireBarberAccess(AuthenticatedUser authUser, UUID barberId) {
        if (authUser == null) {
            throw new AccessDeniedException("Authentication required");
        }
        if ("BARBER".equals(authUser.getRole())) {
            UUID ownBarberId = resolveBarberIdForUser(authUser);
            if (ownBarberId == null || !ownBarberId.equals(barberId)) {
                throw new AccessDeniedException("Barbers may only access their own schedule");
            }
            return barberRepository.findById(barberId)
                    .orElseThrow(() -> new IllegalArgumentException("Barber not found"));
        }
        UUID orgId = requireOrganizationId(authUser);
        Barber barber = requireBarberInOrganization(orgId, barberId);
        requireBranchAccess(authUser, barber.getBranch().getId());
        return barber;
    }

    @Transactional(readOnly = true)
    public ServiceEntity requireServiceInOrganization(UUID organizationId, UUID serviceId) {
        ServiceEntity service = serviceRepository.findById(serviceId)
                .orElseThrow(() -> new IllegalArgumentException("Service not found"));
        if (service.getBranch() == null
                || service.getBranch().getOrganization() == null
                || !service.getBranch().getOrganization().getId().equals(organizationId)) {
            throw new AccessDeniedException("Service does not belong to your organization");
        }
        return service;
    }

    @Transactional(readOnly = true)
    public ServiceEntity requireServiceAccess(AuthenticatedUser authUser, UUID serviceId) {
        UUID orgId = requireOrganizationId(authUser);
        ServiceEntity service = requireServiceInOrganization(orgId, serviceId);
        requireBranchAccess(authUser, service.getBranch().getId());
        return service;
    }

    @Transactional(readOnly = true)
    public Appointment requireAppointmentAccess(AuthenticatedUser authUser, UUID appointmentId) {
        Appointment appointment = appointmentRepository.findById(appointmentId)
                .orElseThrow(() -> new IllegalArgumentException("Appointment not found"));
        assertAppointmentAccess(authUser, appointment);
        return appointment;
    }

    @Transactional(readOnly = true)
    public void assertAppointmentAccess(AuthenticatedUser authUser, Appointment appointment) {
        if (authUser == null) {
            throw new AccessDeniedException("Authentication required");
        }

        if ("CUSTOMER".equals(authUser.getRole())) {
            if (authUser.getCustomerId() != null && appointment.getCustomer() != null
                    && authUser.getCustomerId().equals(appointment.getCustomer().getId())) {
                return;
            }
            User user = userRepository.findById(authUser.getUserId()).orElse(null);
            if (user != null && user.getCustomer() != null && appointment.getCustomer() != null) {
                if (user.getCustomer().getId().equals(appointment.getCustomer().getId())) {
                    return;
                }
                if (user.getCustomer().getPhone() != null
                        && user.getCustomer().getPhone().equals(appointment.getCustomer().getPhone())) {
                    return;
                }
            }
            throw new AccessDeniedException("Cannot access another customer's appointment");
        }



        UUID orgId = appointment.getBranch() != null && appointment.getBranch().getOrganization() != null
                ? appointment.getBranch().getOrganization().getId()
                : null;
        if (orgId != null && authUser.getOrganizationId() != null && !authUser.getOrganizationId().equals(orgId)) {
            throw new AccessDeniedException("Appointment not in your organization");
        }

        if ("BARBER".equals(authUser.getRole())) {
            UUID ownBarberId = resolveBarberIdForUser(authUser);
            if (ownBarberId == null || appointment.getBarber() == null || !appointment.getBarber().getId().equals(ownBarberId)) {
                throw new AccessDeniedException("Barbers may only access their own appointments");
            }
            return;
        }

        if (appointment.getBranch() != null) {
            requireBranchAccess(authUser, appointment.getBranch().getId());
        }
    }


    @Transactional(readOnly = true)
    public Customer requireCustomerDataAccess(AuthenticatedUser authUser, UUID customerId) {
        if (authUser == null) {
            throw new AccessDeniedException("Authentication required");
        }

        if ("CUSTOMER".equals(authUser.getRole()) && authUser.getCustomerId() != null) {
            if (!authUser.getCustomerId().equals(customerId)) {
                throw new AccessDeniedException("Cannot access another customer's profile");
            }
            return customerRepository.findById(customerId)
                    .orElseThrow(() -> new IllegalArgumentException("Customer not found"));
        }

        UUID orgId = requireOrganizationId(authUser);
        if (!appointmentRepository.existsByCustomerIdAndBranchOrganizationId(customerId, orgId)) {
            throw new AccessDeniedException("Customer has no history with your organization");
        }
        return customerRepository.findById(customerId)
                .orElseThrow(() -> new IllegalArgumentException("Customer not found"));
    }

    @Transactional(readOnly = true)
    public WalkinQueue requireQueueItemAccess(AuthenticatedUser authUser, UUID queueId) {
        WalkinQueue item = walkinQueueRepository.findById(queueId)
                .orElseThrow(() -> new IllegalArgumentException("Queue item not found"));
        requireBranchAccess(authUser, item.getBranch().getId());
        return item;
    }

    @Transactional(readOnly = true)
    public void assertCustomerOwnsResource(AuthenticatedUser authUser, UUID customerId) {
        if (authUser == null || authUser.getCustomerId() == null
                || !authUser.getCustomerId().equals(customerId)) {
            throw new AccessDeniedException("Customer ownership required");
        }
    }

    @Transactional(readOnly = true)
    public UUID requireOwnBarberId(AuthenticatedUser authUser) {
        if (authUser == null || !"BARBER".equals(authUser.getRole())) {
            throw new AccessDeniedException("Barber account required");
        }
        UUID barberId = resolveBarberIdForUser(authUser);
        if (barberId == null) {
            throw new AccessDeniedException("Barber profile not linked to this account");
        }
        return barberId;
    }

    private UUID resolveBarberIdForUser(AuthenticatedUser authUser) {
        return userRepository.findById(authUser.getUserId())
                .map(user -> user.getBarber() != null ? user.getBarber().getId() : null)
                .orElse(null);
    }

    private boolean isBranchScopedRole(String role) {
        return "BRANCH_MANAGER".equals(role)
                || "RECEPTIONIST".equals(role)
                || "CASHIER".equals(role)
                || "BARBER".equals(role);
    }
}
