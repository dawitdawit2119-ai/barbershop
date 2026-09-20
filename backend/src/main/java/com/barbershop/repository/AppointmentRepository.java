package com.barbershop.repository;

import com.barbershop.domain.Appointment;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import jakarta.persistence.LockModeType;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface AppointmentRepository extends JpaRepository<Appointment, UUID> {

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT a FROM Appointment a WHERE a.id = :id")
    Optional<Appointment> findByIdForUpdate(@Param("id") UUID id);

    List<Appointment> findByBranchIdAndStartTimeBetween(UUID branchId, ZonedDateTime start, ZonedDateTime end);

    List<Appointment> findByBarberIdAndStartTimeBetween(UUID barberId, ZonedDateTime start, ZonedDateTime end);

    List<Appointment> findByBarberIdAndStartTimeBetweenOrderByStartTimeAsc(UUID barberId, ZonedDateTime start, ZonedDateTime end);

    List<Appointment> findByCustomerIdAndStatusOrderByStartTimeDesc(UUID customerId, String status);

    List<Appointment> findByCustomerIdAndStatusInOrderByStartTimeAsc(UUID customerId, List<String> statuses);

    List<Appointment> findByBarberIdAndStatus(UUID barberId, String status);

    @Query("SELECT DISTINCT a.customer.id FROM Appointment a WHERE a.branch.organization.id = :orgId")
    List<UUID> findDistinctCustomerIdsByOrganizationId(@Param("orgId") UUID orgId);

    @Query("SELECT CASE WHEN COUNT(a) > 0 THEN true ELSE false END FROM Appointment a "
            + "WHERE a.customer.id = :customerId AND a.branch.organization.id = :orgId")
    boolean existsByCustomerIdAndBranchOrganizationId(@Param("customerId") UUID customerId,
                                                      @Param("orgId") UUID orgId);

    @Query("SELECT a FROM Appointment a WHERE a.customer.id = :customerId "
            + "AND a.branch.organization.id = :orgId AND a.status = :status")
    List<Appointment> findByCustomerIdAndBranchOrganizationIdAndStatus(
            @Param("customerId") UUID customerId,
            @Param("orgId") UUID orgId,
            @Param("status") String status);

    @Query(value = """
            SELECT EXTRACT(DOW FROM a.start_time) AS dow,
                   EXTRACT(HOUR FROM a.start_time) AS hour,
                   COUNT(*) AS bookings
            FROM appointments a
            JOIN branches b ON b.id = a.branch_id
            WHERE b.organization_id = :orgId
              AND a.start_time >= :start
              AND a.start_time < :end
              AND a.status NOT IN ('CANCELLED', 'NO_SHOW')
            GROUP BY 1, 2
            ORDER BY 1, 2
            """, nativeQuery = true)
    List<Object[]> countBookingsByDowAndHour(@Param("orgId") UUID orgId,
                                             @Param("start") ZonedDateTime start,
                                             @Param("end") ZonedDateTime end);

    @Query(value = """
            SELECT EXTRACT(HOUR FROM a.start_time) AS hour,
                   COUNT(*) AS bookings
            FROM appointments a
            WHERE a.branch_id = :branchId
              AND a.start_time >= :start
              AND a.start_time < :end
              AND a.status NOT IN ('CANCELLED', 'NO_SHOW')
            GROUP BY 1
            ORDER BY 1
            """, nativeQuery = true)
    List<Object[]> countBookingsByHourForBranch(@Param("branchId") UUID branchId,
                                                @Param("start") ZonedDateTime start,
                                                @Param("end") ZonedDateTime end);

    /**
     * Active holds that block a barber's calendar. Includes PENDING_PAYMENT so unpaid
     * deposits cannot be double-booked while the hold is live.
     */
    @Query("SELECT a FROM Appointment a WHERE a.barber.id = :barberId "
            + "AND a.status IN ('PENDING_PAYMENT', 'BOOKED', 'ARRIVED', 'IN_SERVICE') "
            + "AND a.startTime < :endTime AND a.endTime > :startTime")
    List<Appointment> findConflictingAppointments(@Param("barberId") UUID barberId,
                                                 @Param("startTime") ZonedDateTime startTime,
                                                 @Param("endTime") ZonedDateTime endTime);

    @Query("SELECT a FROM Appointment a WHERE a.status = 'PENDING_PAYMENT' "
            + "AND a.holdExpiresAt IS NOT NULL AND a.holdExpiresAt < :now")
    List<Appointment> findExpiredPaymentHolds(@Param("now") ZonedDateTime now);

    @Query("SELECT a FROM Appointment a WHERE a.status IN ('BOOKED', 'PENDING_PAYMENT') "
            + "AND a.startTime < :cutoff AND a.startTime >= :windowStart")
    List<Appointment> findStaleUnarrivedAppointments(@Param("windowStart") ZonedDateTime windowStart,
                                                     @Param("cutoff") ZonedDateTime cutoff);

    @Query("SELECT a FROM Appointment a WHERE a.barber.id = :barberId "
            + "AND a.status IN ('PENDING_PAYMENT', 'BOOKED', 'ARRIVED', 'IN_SERVICE') "
            + "AND a.startTime < :dayEnd AND a.endTime > :dayStart")
    List<Appointment> findActiveOnBarberDay(@Param("barberId") UUID barberId,
                                            @Param("dayStart") ZonedDateTime dayStart,
                                            @Param("dayEnd") ZonedDateTime dayEnd);

    @Query("SELECT a FROM Appointment a WHERE a.branch.id = :branchId "
            + "AND a.status IN ('PENDING_PAYMENT', 'BOOKED', 'ARRIVED', 'IN_SERVICE') "
            + "AND a.startTime >= :dayStart AND a.startTime < :dayEnd")
    List<Appointment> findActiveOnBranchDay(@Param("branchId") UUID branchId,
                                            @Param("dayStart") ZonedDateTime dayStart,
                                            @Param("dayEnd") ZonedDateTime dayEnd);
}
