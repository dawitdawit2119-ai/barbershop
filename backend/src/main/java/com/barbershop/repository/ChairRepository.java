package com.barbershop.repository;

import com.barbershop.domain.Chair;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.UUID;

public interface ChairRepository extends JpaRepository<Chair, UUID> {
    List<Chair> findByBranchIdOrderBySortOrderAsc(UUID branchId);

    long countByBranchIdAndIsActiveTrue(UUID branchId);
}
