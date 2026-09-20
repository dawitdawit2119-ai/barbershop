package com.barbershop.repository;

import com.barbershop.domain.BranchQueueCounter;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.Optional;
import java.util.UUID;

@Repository
public interface BranchQueueCounterRepository extends JpaRepository<BranchQueueCounter, UUID> {

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT c FROM BranchQueueCounter c WHERE c.branchId = :branchId")
    Optional<BranchQueueCounter> findByIdForUpdate(@Param("branchId") UUID branchId);
}
