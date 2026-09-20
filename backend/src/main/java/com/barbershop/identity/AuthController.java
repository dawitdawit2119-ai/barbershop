package com.barbershop.identity;

import com.barbershop.api.dto.LoginRequest;
import com.barbershop.api.dto.RefreshRequest;
import com.barbershop.security.AuthenticatedUser;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/auth")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class AuthController {

    private final AuthService authService;
    private final OrganizationRegistrationService registrationService;
    private final PasswordResetService passwordResetService;
    private final EmailVerificationService emailVerificationService;
    private final SessionService sessionService;

    @PostMapping("/login")
    public ResponseEntity<AuthService.AuthResponse> login(
            @Valid @RequestBody LoginRequest request,
            HttpServletRequest httpRequest) {
        return ResponseEntity.ok(authService.login(
                request.getEmail(),
                request.getPassword(),
                request.getDeviceLabel(),
                httpRequest.getHeader("User-Agent")));
    }

    @PostMapping("/refresh")
    public ResponseEntity<AuthService.AuthResponse> refresh(@Valid @RequestBody RefreshRequest request) {
        return ResponseEntity.ok(authService.refresh(request.getRefreshToken()));
    }

    @PostMapping("/logout")
    public ResponseEntity<Void> logout(@AuthenticationPrincipal AuthenticatedUser user) {
        if (user != null) {
            authService.logout(user.getUserId());
        }
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/forgot-password")
    public ResponseEntity<Void> forgotPassword(@Valid @RequestBody ForgotPasswordRequest request) {
        passwordResetService.requestReset(request.getEmail());
        return ResponseEntity.accepted().build();
    }

    @PostMapping("/reset-password")
    public ResponseEntity<Void> resetPassword(@Valid @RequestBody ResetPasswordRequest request) {
        passwordResetService.resetPassword(request.getToken(), request.getNewPassword());
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/verify-email")
    public ResponseEntity<Void> verifyEmail(@RequestParam String token) {
        emailVerificationService.verifyEmail(token);
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/resend-verification")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<Void> resendVerification(@AuthenticationPrincipal AuthenticatedUser user) {
        emailVerificationService.resendForUser(user.getUserId());
        return ResponseEntity.accepted().build();
    }

    @GetMapping("/sessions")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<List<SessionService.SessionSummary>> listSessions(
            @AuthenticationPrincipal AuthenticatedUser user) {
        return ResponseEntity.ok(sessionService.listSessions(user.getUserId()));
    }

    @DeleteMapping("/sessions/{sessionId}")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<Void> revokeSession(
            @AuthenticationPrincipal AuthenticatedUser user,
            @PathVariable UUID sessionId) {
        sessionService.revokeSession(user.getUserId(), sessionId);
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/register/shop")
    public ResponseEntity<AuthService.AuthResponse> registerShop(
            @RequestBody OrganizationRegistrationService.ShopRegisterRequest request) {
        return ResponseEntity.ok(registrationService.registerShop(request));
    }

    @PostMapping("/register/customer")
    public ResponseEntity<AuthService.AuthResponse> registerCustomer(
            @RequestBody OrganizationRegistrationService.CustomerRegisterRequest request) {
        return ResponseEntity.ok(registrationService.registerCustomer(request));
    }

    @GetMapping("/me")
    public ResponseEntity<AuthService.AuthResponse> me(@AuthenticationPrincipal AuthenticatedUser user) {
        if (user == null) {
            return ResponseEntity.status(401).build();
        }
        return ResponseEntity.ok(authService.me(user));
    }

    @Data
    public static class ForgotPasswordRequest {
        @NotBlank
        private String email;
    }

    @Data
    public static class ResetPasswordRequest {
        @NotBlank
        private String token;
        @NotBlank
        private String newPassword;
    }
}
