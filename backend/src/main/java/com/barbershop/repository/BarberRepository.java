package com.barbershop.repository;

import com.barbershop.domain.Barber;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.UUID;

@Repository
public interface BarberRepository extends JpaRepository<Barber, UUID> {
    List<Barber> findByBranchId(UUID branchId);
    List<Barber> findByBranchIdAndIsAvailableTrue(UUID branchId);
}
