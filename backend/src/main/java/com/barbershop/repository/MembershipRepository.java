package com.barbershop.repository;

import com.barbershop.domain.Membership;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.UUID;

@Repository
public interface MembershipRepository extends JpaRepository<Membership, UUID> {
    List<Membership> findByIsActiveTrueOrderByMonthlyPriceEtbAsc();
}
