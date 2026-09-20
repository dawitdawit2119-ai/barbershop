package com.barbershop.repository;

import com.barbershop.domain.SubscriptionInvoice;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface SubscriptionInvoiceRepository extends JpaRepository<SubscriptionInvoice, UUID> {
    List<SubscriptionInvoice> findByOrganizationIdOrderByCreatedAtDesc(UUID organizationId);

    Optional<SubscriptionInvoice> findByChapaTxRef(String chapaTxRef);
}
