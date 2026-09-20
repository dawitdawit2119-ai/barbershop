package com.barbershop.audit;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.UUID;

@Repository
public interface AuditLogRepository extends JpaRepository<AuditLog, UUID> {
    List<AuditLog> findTop50ByOrderByCreatedAtDesc();

    List<AuditLog> findTop50ByEntityNameAndEntityIdOrderByCreatedAtDesc(String entityName, String entityId);

    List<AuditLog> findTop100ByActionStartingWithOrderByCreatedAtDesc(String actionPrefix);
}
