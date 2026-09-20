package com.barbershop.repository;

import com.barbershop.domain.TaxFiling;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.UUID;

public interface TaxFilingRepository extends JpaRepository<TaxFiling, UUID> {
    List<TaxFiling> findByOrganizationIdOrderByPeriodEndDesc(UUID organizationId);
}
