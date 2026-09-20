package com.barbershop.repository;

import com.barbershop.domain.BarberScheduleException;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface BarberScheduleExceptionRepository extends JpaRepository<BarberScheduleException, UUID> {

    List<BarberScheduleException> findByBarberIdAndExceptionDate(UUID barberId, LocalDate exceptionDate);

    @Query("SELECT e FROM BarberScheduleException e WHERE e.barber.id = :barberId AND e.exceptionDate = :date")
    List<BarberScheduleException> findActiveOnDate(@Param("barberId") UUID barberId, @Param("date") LocalDate date);

    @Modifying
    @Transactional
    void deleteByBarberIdAndExceptionDate(UUID barberId, LocalDate exceptionDate);
}
