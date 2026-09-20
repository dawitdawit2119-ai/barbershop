package com.barbershop.payroll;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

@Repository
public interface PayrollRunRepository extends JpaRepository<PayrollRun, UUID> {
    List<PayrollRun> findByBranchIdOrderByCreatedAtDesc(UUID branchId);

    @Query("""
            SELECT r FROM PayrollRun r
            WHERE r.branch.id = :branchId
              AND r.status IN ('APPROVED', 'PAID')
              AND r.periodStart <= :periodEnd
              AND r.periodEnd >= :periodStart
            """)
    List<PayrollRun> findLockedOverlapping(
            @Param("branchId") UUID branchId,
            @Param("periodStart") LocalDate periodStart,
            @Param("periodEnd") LocalDate periodEnd);
}
