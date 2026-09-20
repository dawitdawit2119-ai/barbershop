package com.barbershop.payment;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface ManualPaymentSubmissionRepository extends JpaRepository<ManualPaymentSubmission, UUID> {
    List<ManualPaymentSubmission> findByStatusOrderByCreatedAtDesc(String status);
    Optional<ManualPaymentSubmission> findByTransactionReference(String transactionReference);
    List<ManualPaymentSubmission> findTop50ByCustomerIdOrderByCreatedAtDesc(UUID customerId);
}
