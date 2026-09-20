package com.barbershop.repository;

import com.barbershop.domain.ServiceCompletion;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.UUID;

@Repository
public interface ServiceCompletionRepository extends JpaRepository<ServiceCompletion, UUID> {
}
