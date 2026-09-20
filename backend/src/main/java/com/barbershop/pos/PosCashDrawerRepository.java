package com.barbershop.pos;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface PosCashDrawerRepository extends JpaRepository<PosCashDrawer, UUID> {
    Optional<PosCashDrawer> findByBranchIdAndStatus(UUID branchId, String status);

    List<PosCashDrawer> findByBranchIdOrderByOpenedAtDesc(UUID branchId);
}
