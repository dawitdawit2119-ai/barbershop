package com.barbershop.booking;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface BarberTimeOffRepository extends JpaRepository<BarberTimeOff, UUID> {

    @Query("""
            SELECT t FROM BarberTimeOff t
            WHERE t.barber.id = :barberId
              AND :date BETWEEN t.startDate AND t.endDate
            """)
    Optional<BarberTimeOff> findActiveOnDate(@Param("barberId") UUID barberId, @Param("date") LocalDate date);

    List<BarberTimeOff> findByBarber_IdOrderByStartDateDesc(UUID barberId);
}
