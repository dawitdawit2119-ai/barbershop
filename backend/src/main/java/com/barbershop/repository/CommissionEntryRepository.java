package com.barbershop.repository;

import com.barbershop.domain.CommissionEntry;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.Optional;
import java.util.UUID;

@Repository
public interface CommissionEntryRepository extends JpaRepository<CommissionEntry, UUID> {
    Optional<CommissionEntry> findByAppointmentId(UUID appointmentId);
}
