package com.barbershop.identity;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface UserRepository extends JpaRepository<User, UUID> {
    Optional<User> findByEmail(String email);
    Optional<User> findByEmailVerificationToken(String token);
    Optional<User> findByRefreshToken(String refreshToken);
    List<User> findByOrganizationIdOrderByEmailAsc(UUID organizationId);

    List<User> findByOrganizationIdAndRole(UUID organizationId, String role);

    List<User> findByCustomerId(UUID customerId);
}
