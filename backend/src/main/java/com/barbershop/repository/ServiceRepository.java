package com.barbershop.repository;

import com.barbershop.domain.ServiceEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;

@Repository
public interface ServiceRepository extends JpaRepository<ServiceEntity, UUID> {
    List<ServiceEntity> findByBranchId(UUID branchId);

    @Query("SELECT COALESCE(MIN(s.priceEtb), 0) FROM ServiceEntity s WHERE s.branch.id = :branchId")
    BigDecimal findMinPriceByBranchId(@Param("branchId") UUID branchId);
}
