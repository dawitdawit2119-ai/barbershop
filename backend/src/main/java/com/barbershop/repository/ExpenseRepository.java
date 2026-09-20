package com.barbershop.repository;

import com.barbershop.domain.Expense;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

public interface ExpenseRepository extends JpaRepository<Expense, UUID> {
    List<Expense> findByOrganizationIdAndExpenseDateBetweenOrderByExpenseDateDesc(
            UUID organizationId, LocalDate start, LocalDate end);

    @Query("SELECT COALESCE(SUM(e.amountEtb), 0) FROM Expense e WHERE e.organization.id = :orgId "
            + "AND e.expenseDate BETWEEN :start AND :end AND e.taxDeductible = true")
    BigDecimal sumDeductible(@Param("orgId") UUID orgId,
                             @Param("start") LocalDate start,
                             @Param("end") LocalDate end);

    @Query("SELECT COALESCE(SUM(e.amountEtb), 0) FROM Expense e WHERE e.organization.id = :orgId "
            + "AND e.expenseDate BETWEEN :start AND :end")
    BigDecimal sumAll(@Param("orgId") UUID orgId,
                      @Param("start") LocalDate start,
                      @Param("end") LocalDate end);
}
