package com.barbershop.repository;

import com.barbershop.domain.Branch;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.UUID;

@Repository
public interface BranchRepository extends JpaRepository<Branch, UUID> {
    List<Branch> findByIsActiveTrue();
    List<Branch> findByOrganizationIdAndIsActiveTrue(UUID organizationId);
    List<Branch> findByOrganizationId(UUID organizationId);
}
