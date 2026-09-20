package com.barbershop.identity;

import com.barbershop.notification.NotificationDispatchService;
import lombok.RequiredArgsConstructor;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.ZonedDateTime;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class PasswordResetService {

    private final UserRepository userRepository;
    private final PasswordResetTokenRepository tokenRepository;
    private final PasswordEncoder passwordEncoder;
    private final NotificationDispatchService notificationDispatchService;

    @Transactional
    public void requestReset(String email) {
        userRepository.findByEmail(email.trim().toLowerCase()).ifPresent(user -> {
            String token = issueToken(user, ZonedDateTime.now().plusHours(1));
            notificationDispatchService.sendPasswordResetEmail(
                    user.getEmail(),
                    "Use this link to reset your password: /reset?token=" + token,
                    user.getCustomer() != null ? user.getCustomer().getId() : null);
        });
    }

    /**
     * Issues a 7-day set-password token and emails a staff invite link.
     */
    @Transactional
    public void sendStaffInvite(User user) {
        String token = issueToken(user, ZonedDateTime.now().plusDays(7));
        notificationDispatchService.sendStaffInvite(
                user.getEmail(),
                "You've been invited to Kemekem. Set your password here: /reset?token=" + token);
    }

    private String issueToken(User user, ZonedDateTime expiresAt) {
        String token = UUID.randomUUID().toString().replace("-", "");
        tokenRepository.save(PasswordResetToken.builder()
                .user(user)
                .token(token)
                .expiresAt(expiresAt)
                .build());
        return token;
    }

    @Transactional
    public void resetPassword(String token, String newPassword) {
        PasswordResetToken reset = tokenRepository.findByTokenAndUsedAtIsNull(token)
                .orElseThrow(() -> new IllegalArgumentException("Invalid or expired reset token"));

        if (reset.getExpiresAt().isBefore(ZonedDateTime.now())) {
            throw new IllegalArgumentException("Reset token expired");
        }

        User user = reset.getUser();
        user.setPasswordHash(passwordEncoder.encode(newPassword));
        userRepository.save(user);

        reset.setUsedAt(ZonedDateTime.now());
        tokenRepository.save(reset);
    }
}
