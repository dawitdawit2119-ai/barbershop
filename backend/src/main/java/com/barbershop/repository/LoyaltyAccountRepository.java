package com.barbershop.repository;

import com.barbershop.domain.LoyaltyAccount;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface LoyaltyAccountRepository extends JpaRepository<LoyaltyAccount, UUID> {
    Optional<LoyaltyAccount> findByCustomerIdAndBarberId(UUID customerId, UUID barberId);
    List<LoyaltyAccount> findByCustomerIdOrderByPointsBalanceDesc(UUID customerId);
}
