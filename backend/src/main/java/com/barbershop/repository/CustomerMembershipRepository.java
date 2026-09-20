package com.barbershop.repository;

import com.barbershop.domain.CustomerMembership;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface CustomerMembershipRepository extends JpaRepository<CustomerMembership, UUID> {
    List<CustomerMembership> findByCustomerIdAndStatusOrderByExpiresAtDesc(UUID customerId, String status);

    Optional<CustomerMembership> findFirstByCustomerIdAndStatusOrderByExpiresAtDesc(UUID customerId, String status);
}
