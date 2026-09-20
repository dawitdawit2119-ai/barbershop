package com.barbershop.repository;

import com.barbershop.domain.PosOrder;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.ZonedDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface PosOrderRepository extends JpaRepository<PosOrder, UUID> {
    List<PosOrder> findByBranchIdAndCreatedAtBetween(UUID branchId, ZonedDateTime start, ZonedDateTime end);

    Optional<PosOrder> findByAppointmentId(UUID appointmentId);

    Optional<PosOrder> findByClientOperationId(UUID clientOperationId);

    @Query("SELECT o FROM PosOrder o WHERE o.customer.id = :customerId AND o.branch.organization.id = :orgId")
    List<PosOrder> findByCustomerIdAndBranchOrganizationId(@Param("customerId") UUID customerId,
                                                           @Param("orgId") UUID orgId);

    @Query("SELECT o FROM PosOrder o WHERE o.branch.organization.id = :orgId "
            + "AND o.createdAt >= :start AND o.createdAt < :end")
    List<PosOrder> findByOrganizationIdAndCreatedAtBetween(@Param("orgId") UUID orgId,
                                                           @Param("start") ZonedDateTime start,
                                                           @Param("end") ZonedDateTime end);

    @Query("SELECT o FROM PosOrder o WHERE o.branch.id = :branchId "
            + "AND o.createdAt >= :start AND o.createdAt < :end")
    List<PosOrder> findPaidOrdersInPeriod(@Param("branchId") UUID branchId,
                                          @Param("start") ZonedDateTime start,
                                          @Param("end") ZonedDateTime end);
}
