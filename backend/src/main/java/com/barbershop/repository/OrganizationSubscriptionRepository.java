package com.barbershop.repository;

import com.barbershop.domain.OrganizationSubscription;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface OrganizationSubscriptionRepository extends JpaRepository<OrganizationSubscription, UUID> {
    Optional<OrganizationSubscription> findByOrganizationId(UUID organizationId);

    List<OrganizationSubscription> findByStatusIn(List<String> statuses);
}
