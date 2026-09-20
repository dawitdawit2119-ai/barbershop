package com.barbershop.repository;

import com.barbershop.domain.NotificationLog;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.UUID;

@Repository
public interface NotificationLogRepository extends JpaRepository<NotificationLog, UUID> {
    List<NotificationLog> findTop50ByCustomerIdOrderBySentAtDesc(UUID customerId);

    List<NotificationLog> findTop50ByRecipientPhoneOrderBySentAtDesc(String recipientPhone);

    List<NotificationLog> findByMarketingRuleIdOrderBySentAtDesc(UUID marketingRuleId);

    long countByMarketingRuleIdAndStatus(UUID marketingRuleId, String status);
}
