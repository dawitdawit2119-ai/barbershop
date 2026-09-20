package com.barbershop.security;

import com.barbershop.domain.Branch;
import com.barbershop.domain.Organization;
import com.barbershop.identity.User;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

class JwtServiceTest {

    private JwtService jwtService;

    @BeforeEach
    void setUp() {
        jwtService = new JwtService("barbershop-os-dev-secret-key-change-in-production-32chars", 60, 30);
    }

    @Test
    void generateAndValidateToken() {
        Organization org = Organization.builder().id(UUID.randomUUID()).name("Kemekem").build();
        Branch branch = Branch.builder().id(UUID.randomUUID()).name("Bole").area("Bole").build();

        User user = User.builder()
                .id(UUID.randomUUID())
                .email("dawit@kemekem.et")
                .role("BARBER")
                .organization(org)
                .branch(branch)
                .isActive(true)
                .build();

        String token = jwtService.generateAccessToken(user);

        assertTrue(jwtService.isTokenValid(token));
        assertEquals(user.getId().toString(), jwtService.parseToken(token).getSubject());
        assertEquals("BARBER", jwtService.parseToken(token).get("role", String.class));
    }

    @Test
    void impersonationTokenIncludesSupportClaims() {
        Organization org = Organization.builder().id(UUID.randomUUID()).name("Kemekem").build();
        User target = User.builder()
                .id(UUID.randomUUID())
                .email("admin@kemekem.et")
                .role("ADMIN")
                .organization(org)
                .isActive(true)
                .build();
        UUID impersonator = UUID.randomUUID();

        String token = jwtService.generateImpersonationToken(target, impersonator, 30);
        assertTrue(jwtService.isTokenValid(token));
        assertEquals(impersonator.toString(), jwtService.parseToken(token).get("impersonatorUserId", String.class));
        assertEquals(Boolean.TRUE, jwtService.parseToken(token).get("supportSession", Boolean.class));
    }
}
