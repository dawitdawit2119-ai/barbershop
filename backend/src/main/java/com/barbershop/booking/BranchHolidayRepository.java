package com.barbershop.booking;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface BranchHolidayRepository extends JpaRepository<BranchHoliday, UUID> {
    Optional<BranchHoliday> findByBranchIdAndHolidayDate(UUID branchId, LocalDate holidayDate);

    List<BranchHoliday> findByBranchIdOrderByHolidayDateAsc(UUID branchId);
}
