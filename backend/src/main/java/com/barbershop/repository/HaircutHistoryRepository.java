package com.barbershop.repository;

import com.barbershop.domain.HaircutHistory;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface HaircutHistoryRepository extends JpaRepository<HaircutHistory, UUID> {
    List<HaircutHistory> findByCustomerIdOrderByCreatedAtDesc(UUID customerId);
    Optional<HaircutHistory> findFirstByCustomerIdOrderByCreatedAtDesc(UUID customerId);
    Optional<HaircutHistory> findByAppointmentId(UUID appointmentId);
}
