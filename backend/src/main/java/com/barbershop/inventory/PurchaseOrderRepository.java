package com.barbershop.inventory;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.ZonedDateTime;
import java.util.List;
import java.util.UUID;

@Repository
public interface PurchaseOrderRepository extends JpaRepository<PurchaseOrder, UUID> {
    List<PurchaseOrder> findByBranchIdAndStatusAndReceivedAtBetween(UUID branchId, String status,
                                                                    ZonedDateTime start, ZonedDateTime end);

    @Query("SELECT po FROM PurchaseOrder po WHERE po.branch.organization.id = :orgId ORDER BY po.createdAt DESC")
    List<PurchaseOrder> findByBranchOrganizationIdOrderByCreatedAtDesc(@Param("orgId") UUID orgId);
}
