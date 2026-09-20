package com.barbershop.erp;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

@Repository
public interface ErpPermissionRepository extends JpaRepository<ErpPermission, String> {
}
