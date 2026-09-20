package com.barbershop.repository;

import com.barbershop.domain.ShiftTemplate;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.UUID;

public interface ShiftTemplateRepository extends JpaRepository<ShiftTemplate, UUID> {
    List<ShiftTemplate> findByBranchIdOrderByStartTimeAsc(UUID branchId);
}
