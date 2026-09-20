package com.barbershop.identity;

import com.barbershop.domain.Barber;
import com.barbershop.erp.ErpPermissionService;
import com.barbershop.repository.BarberRepository;
import com.barbershop.security.AuthenticatedUser;
import com.barbershop.service.SaasSubscriptionService;
import com.barbershop.security.JwtService;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.security.authentication.BadCredentialsException;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.ZonedDateTime;
import java.util.Locale;
import java.util.Set;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class AuthService {

    private final UserRepository userRepository;
    private final UserSessionRepository sessionRepository;
    private final BarberRepository barberRepository;
    private final ErpPermissionService erpPermissionService;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;
    private final SaasSubscriptionService saasSubscriptionService;

    @Data
    @Builder
    public static class AuthResponse {
        private String token;
        private String refreshToken;
        private UUID sessionId;
        private UUID userId;
        private String email;
        private String role;
        private UUID organizationId;
        private UUID branchId;
        private UUID customerId;
        private UUID barberId;
        private Set<String> permissions;
        private boolean emailVerified;
    }

    @Transactional
    public AuthResponse login(String email, String rawPassword, String deviceLabel, String userAgent) {
        User user = authenticate(email, rawPassword);
        return buildAuthResponse(user, issueRefreshToken(user, deviceLabel, userAgent));
    }

    @Transactional
    public AuthResponse login(String email, String rawPassword) {
        return login(email, rawPassword, null, null);
    }

    @Transactional
    public AuthResponse refresh(String refreshToken) {
        UserSession session = sessionRepository.findByRefreshToken(refreshToken).orElse(null);
        User user;

        if (session != null) {
            if (session.getExpiresAt().isBefore(ZonedDateTime.now())) {
                sessionRepository.delete(session);
                throw new BadCredentialsException("Refresh token expired");
            }
            user = session.getUser();
            session.setLastUsedAt(ZonedDateTime.now());
            sessionRepository.save(session);
            assertUserOrgCanOperate(user);
            return buildAuthResponse(user, refreshToken, session.getId());
        }

        user = userRepository.findByRefreshToken(refreshToken)
                .orElseThrow(() -> new BadCredentialsException("Invalid refresh token"));

        if (!Boolean.TRUE.equals(user.getIsActive())) {
            throw new BadCredentialsException("Account is inactive");
        }

        if (user.getRefreshTokenExpiresAt() != null
                && user.getRefreshTokenExpiresAt().isBefore(ZonedDateTime.now())) {
            user.setRefreshToken(null);
            user.setRefreshTokenExpiresAt(null);
            userRepository.save(user);
            throw new BadCredentialsException("Refresh token expired");
        }

        assertUserOrgCanOperate(user);
        return buildAuthResponse(user, issueRefreshToken(user, null, null));
    }

    @Transactional
    public void logout(UUID userId) {
        userRepository.findById(userId).ifPresent(user -> {
            user.setRefreshToken(null);
            user.setRefreshTokenExpiresAt(null);
            userRepository.save(user);
        });
        sessionRepository.findByUserIdOrderByCreatedAtDesc(userId)
                .forEach(sessionRepository::delete);
    }

    @Transactional(readOnly = true)
    public AuthResponse me(AuthenticatedUser user) {
        User entity = userRepository.findById(user.getUserId())
                .orElseThrow(() -> new BadCredentialsException("User not found"));
        return AuthResponse.builder()
                .userId(user.getUserId())
                .email(user.getEmail())
                .role(user.getRole())
                .organizationId(user.getOrganizationId())
                .branchId(user.getBranchId())
                .customerId(user.getCustomerId())
                .barberId(resolveBarberId(entity))
                .permissions(erpPermissionService.resolvePermissions(user))
                .emailVerified(Boolean.TRUE.equals(entity.getEmailVerified()))
                .build();
    }

    private User authenticate(String email, String rawPassword) {
        User user = userRepository.findByEmail(email.trim().toLowerCase())
                .orElseThrow(() -> new BadCredentialsException("Invalid email or password"));

        if (!Boolean.TRUE.equals(user.getIsActive())) {
            throw new BadCredentialsException("Account is suspended or inactive");
        }

        if (!passwordEncoder.matches(rawPassword, user.getPasswordHash())) {
            throw new BadCredentialsException("Invalid email or password");
        }

        assertUserOrgCanOperate(user);
        return user;
    }

    private void assertUserOrgCanOperate(User user) {
        if (user.getOrganization() != null) {
            saasSubscriptionService.assertOrgCanOperate(user.getOrganization().getId());
        }
    }

    private String issueRefreshToken(User user, String deviceLabel, String userAgent) {
        String refreshToken = jwtService.generateRefreshToken();
        ZonedDateTime expiresAt = ZonedDateTime.now().plusDays(jwtService.getRefreshTokenDays());

        user.setRefreshToken(refreshToken);
        user.setRefreshTokenExpiresAt(expiresAt);
        userRepository.save(user);

        sessionRepository.save(UserSession.builder()
                .user(user)
                .refreshToken(refreshToken)
                .deviceLabel(deviceLabel)
                .userAgent(userAgent)
                .expiresAt(expiresAt)
                .lastUsedAt(ZonedDateTime.now())
                .build());

        return refreshToken;
    }

    private AuthResponse buildAuthResponse(User user, String refreshToken) {
        UserSession session = sessionRepository.findByRefreshToken(refreshToken).orElse(null);
        return buildAuthResponse(user, refreshToken, session != null ? session.getId() : null);
    }

    private AuthResponse buildAuthResponse(User user, String refreshToken, UUID sessionId) {
        return AuthResponse.builder()
                .token(jwtService.generateAccessToken(user))
                .refreshToken(refreshToken)
                .sessionId(sessionId)
                .userId(user.getId())
                .email(user.getEmail())
                .role(user.getRole())
                .organizationId(user.getOrganization() != null ? user.getOrganization().getId() : null)
                .branchId(user.getBranch() != null ? user.getBranch().getId() : null)
                .customerId(user.getCustomer() != null ? user.getCustomer().getId() : null)
                .barberId(resolveBarberId(user))
                .permissions(resolvePermissionsForUser(user))
                .emailVerified(Boolean.TRUE.equals(user.getEmailVerified()))
                .build();
    }

    private Set<String> resolvePermissionsForUser(User user) {
        AuthenticatedUser authUser = new AuthenticatedUser(
                user.getId(),
                user.getEmail(),
                user.getRole(),
                user.getOrganization() != null ? user.getOrganization().getId() : null,
                user.getBranch() != null ? user.getBranch().getId() : null,
                user.getCustomer() != null ? user.getCustomer().getId() : null,
                Boolean.TRUE.equals(user.getIsActive())
        );
        return erpPermissionService.resolvePermissions(authUser);
    }

    private UUID resolveBarberId(User user) {
        if (user.getBarber() != null) {
            return user.getBarber().getId();
        }
        if (!"BARBER".equals(user.getRole()) || user.getBranch() == null) {
            return null;
        }
        String localPart = user.getEmail().contains("@")
                ? user.getEmail().substring(0, user.getEmail().indexOf('@'))
                : user.getEmail();
        String prefix = localPart.toLowerCase(Locale.ROOT);
        return barberRepository.findByBranchId(user.getBranch().getId()).stream()
                .filter(barber -> barber.getFullName() != null
                        && barber.getFullName().toLowerCase(Locale.ROOT).startsWith(prefix))
                .map(Barber::getId)
                .findFirst()
                .orElse(null);
    }
}
