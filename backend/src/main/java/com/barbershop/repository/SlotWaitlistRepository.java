package com.barbershop.repository;

import com.barbershop.domain.SlotWaitlist;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface SlotWaitlistRepository extends JpaRepository<SlotWaitlist, UUID> {
    List<SlotWaitlist> findByBranchIdAndStatusOrderByCreatedAtAsc(UUID branchId, String status);

    Optional<SlotWaitlist> findFirstByBranchIdAndStatusOrderByCreatedAtAsc(UUID branchId, String status);

    List<SlotWaitlist> findByCustomerIdAndStatusOrderByCreatedAtDesc(UUID customerId, String status);

    List<SlotWaitlist> findByStatusAndExpiresAtBefore(String status, java.time.ZonedDateTime expiresBefore);
}
