package com.barbershop.repository;

import com.barbershop.domain.ServiceConsumable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.UUID;

@Repository
public interface ServiceConsumableRepository extends JpaRepository<ServiceConsumable, UUID> {
    List<ServiceConsumable> findByServiceId(UUID serviceId);
}
