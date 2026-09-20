package com.barbershop.erp;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface ErpRoleRepository extends JpaRepository<ErpRole, UUID> {

    Optional<ErpRole> findByCodeAndOrganizationIsNull(String code);

    Optional<ErpRole> findByIdAndOrganizationId(UUID id, UUID organizationId);

    List<ErpRole> findByOrganizationIsNullAndIsActiveTrue();

    List<ErpRole> findByOrganizationIdAndIsActiveTrue(UUID organizationId);
}
