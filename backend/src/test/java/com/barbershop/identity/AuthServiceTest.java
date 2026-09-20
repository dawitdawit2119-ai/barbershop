package com.barbershop.identity;

import com.barbershop.domain.Organization;
import com.barbershop.erp.ErpPermissionService;
import com.barbershop.repository.BarberRepository;
import com.barbershop.security.JwtService;
import com.barbershop.service.SaasSubscriptionService;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.authentication.BadCredentialsException;
import org.springframework.security.crypto.password.PasswordEncoder;

import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class AuthServiceTest {

    @Mock
    private UserRepository userRepository;

    @Mock
    private PasswordEncoder passwordEncoder;

    @Mock
    private JwtService jwtService;

    @Mock
    private BarberRepository barberRepository;

    @Mock
    private ErpPermissionService erpPermissionService;

    @Mock
    private UserSessionRepository sessionRepository;

    @Mock
    private SaasSubscriptionService saasSubscriptionService;

    @InjectMocks
    private AuthService authService;

    @Test
    void login_returnsJwtForValidCredentials() {
        Organization org = Organization.builder().id(UUID.randomUUID()).name("Kemekem").build();
        User user = User.builder()
                .id(UUID.randomUUID())
                .email("admin@kemekem.et")
                .passwordHash("hashed")
                .role("ADMIN")
                .isActive(true)
                .organization(org)
                .build();

        when(userRepository.findByEmail("admin@kemekem.et")).thenReturn(Optional.of(user));
        when(passwordEncoder.matches("password123", "hashed")).thenReturn(true);
        when(jwtService.generateAccessToken(user)).thenReturn("jwt-token");
        when(jwtService.generateRefreshToken()).thenReturn("refresh-token");
        when(jwtService.getRefreshTokenDays()).thenReturn(30L);
        when(userRepository.save(any(User.class))).thenAnswer(inv -> inv.getArgument(0));
        when(sessionRepository.save(any(UserSession.class))).thenAnswer(inv -> inv.getArgument(0));
        when(sessionRepository.findByRefreshToken("refresh-token")).thenReturn(Optional.empty());

        AuthService.AuthResponse response = authService.login("admin@kemekem.et", "password123");

        assertEquals("jwt-token", response.getToken());
        assertEquals("ADMIN", response.getRole());
        assertEquals("admin@kemekem.et", response.getEmail());
    }

    @Test
    void login_rejectsInvalidPassword() {
        User user = User.builder()
                .email("admin@kemekem.et")
                .passwordHash("hashed")
                .isActive(true)
                .build();

        when(userRepository.findByEmail("admin@kemekem.et")).thenReturn(Optional.of(user));
        when(passwordEncoder.matches("wrong", "hashed")).thenReturn(false);

        assertThrows(BadCredentialsException.class, () -> authService.login("admin@kemekem.et", "wrong"));
    }
}
