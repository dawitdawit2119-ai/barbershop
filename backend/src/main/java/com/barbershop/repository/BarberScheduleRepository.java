package com.barbershop.repository;

import com.barbershop.domain.BarberSchedule;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface BarberScheduleRepository extends JpaRepository<BarberSchedule, UUID> {
    List<BarberSchedule> findByBarberIdOrderByDayOfWeekAsc(UUID barberId);
    Optional<BarberSchedule> findByBarberIdAndDayOfWeek(UUID barberId, int dayOfWeek);

    @Modifying
    @Transactional
    void deleteByBarberId(UUID barberId);
}

