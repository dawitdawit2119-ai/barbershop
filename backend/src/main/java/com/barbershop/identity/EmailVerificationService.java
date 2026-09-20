package com.barbershop.identity;

import com.barbershop.notification.NotificationDispatchService;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.UUID;

@Service
@RequiredArgsConstructor
public class EmailVerificationService {

    private final UserRepository userRepository;
    private final NotificationDispatchService notificationDispatchService;

    @Transactional
    public void sendVerificationEmail(User user) {
        if (Boolean.TRUE.equals(user.getEmailVerified())) {
            return;
        }
        String token = UUID.randomUUID().toString().replace("-", "");
        user.setEmailVerificationToken(token);
        userRepository.save(user);

        notificationDispatchService.sendEmailVerification(
                user.getEmail(),
                "Verify your email: /verify-email?token=" + token);
    }

    /** Re-issues a verification token for the signed-in user (no-op when already verified). */
    @Transactional
    public void resendForUser(UUID userId) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new IllegalArgumentException("User not found"));
        sendVerificationEmail(user);
    }

    @Transactional
    public void verifyEmail(String token) {
        User user = userRepository.findByEmailVerificationToken(token)
                .orElseThrow(() -> new IllegalArgumentException("Invalid verification token"));
        user.setEmailVerified(true);
        user.setEmailVerificationToken(null);
        userRepository.save(user);
    }
}
