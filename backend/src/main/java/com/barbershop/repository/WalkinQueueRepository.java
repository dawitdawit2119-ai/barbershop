package com.barbershop.repository;

import com.barbershop.domain.WalkinQueue;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.ZonedDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface WalkinQueueRepository extends JpaRepository<WalkinQueue, UUID> {

    @Query("SELECT q FROM WalkinQueue q WHERE q.branch.id = :branchId AND q.status IN :statuses "
            + "ORDER BY q.priority DESC, q.queueNumber ASC")
    List<WalkinQueue> findByBranchIdAndStatusInOrderByPriorityDescQueueNumberAsc(
            @Param("branchId") UUID branchId,
            @Param("statuses") List<String> statuses);

    /** Prefer priority-aware ordering. */
    @Deprecated
    default List<WalkinQueue> findByBranchIdAndStatusInOrderByQueueNumberAsc(UUID branchId, List<String> statuses) {
        return findByBranchIdAndStatusInOrderByPriorityDescQueueNumberAsc(branchId, statuses);
    }

    List<WalkinQueue> findByBarberIdAndStatusInOrderByQueueNumberAsc(UUID barberId, List<String> statuses);

    @Query("SELECT MAX(q.queueNumber) FROM WalkinQueue q WHERE q.branch.id = :branchId")
    Integer findMaxQueueNumberByBranchId(@Param("branchId") UUID branchId);

    Optional<WalkinQueue> findByCustomerPhoneAndStatusIn(String phone, List<String> statuses);

    @Query("SELECT q FROM WalkinQueue q WHERE q.status = 'NOTIFIED' "
            + "AND q.notifyExpiresAt IS NOT NULL AND q.notifyExpiresAt < :now")
    List<WalkinQueue> findMissedNotifications(@Param("now") ZonedDateTime now);

    @Query("SELECT DISTINCT q.branch.id FROM WalkinQueue q WHERE q.status IN ('WAITING', 'NOTIFIED', 'IN_CHAIR')")
    List<UUID> findDistinctActiveBranchIds();
}
