package com.barbershop.repository;

import com.barbershop.domain.ChairAssignment;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface ChairAssignmentRepository extends JpaRepository<ChairAssignment, UUID> {
    Optional<ChairAssignment> findFirstByChairIdAndEndsAtIsNullOrderByStartsAtDesc(UUID chairId);

    List<ChairAssignment> findByChairBranchIdAndEndsAtIsNull(UUID branchId);

    @Query("SELECT a FROM ChairAssignment a WHERE a.chair.branch.id = :branchId AND a.endsAt IS NULL")
    List<ChairAssignment> findActiveByBranch(@Param("branchId") UUID branchId);
}
