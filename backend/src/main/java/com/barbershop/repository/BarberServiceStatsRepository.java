package com.barbershop.repository;

import com.barbershop.domain.BarberServiceStats;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.Optional;
import java.util.UUID;

@Repository
public interface BarberServiceStatsRepository extends JpaRepository<BarberServiceStats, UUID> {
    Optional<BarberServiceStats> findByBarberIdAndServiceId(UUID barberId, UUID serviceId);
}
