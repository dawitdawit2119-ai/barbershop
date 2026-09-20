package com.barbershop.repository;

import com.barbershop.domain.LoyaltyLedgerEntry;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.Optional;
import java.util.UUID;

@Repository
public interface LoyaltyLedgerRepository extends JpaRepository<LoyaltyLedgerEntry, UUID> {
    Optional<LoyaltyLedgerEntry> findByAppointmentIdAndEntryType(UUID appointmentId, String entryType);

    boolean existsByAppointmentIdAndEntryType(UUID appointmentId, String entryType);
}
