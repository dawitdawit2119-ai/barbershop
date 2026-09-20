package com.barbershop.booking;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.UUID;

@Repository
public interface BarberScheduleBreakRepository extends JpaRepository<BarberScheduleBreak, UUID> {
    List<BarberScheduleBreak> findByBarberIdAndDayOfWeek(UUID barberId, int dayOfWeek);

    List<BarberScheduleBreak> findByBarber_IdOrderByDayOfWeekAscStartTimeAsc(UUID barberId);
}
