package com.barbershop.security;

import com.barbershop.identity.User;
import io.jsonwebtoken.Claims;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.security.Keys;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

import javax.crypto.SecretKey;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.Date;
import java.util.UUID;

@Service
public class JwtService {

    private final SecretKey secretKey;
    private final long accessTokenMinutes;
    private final long refreshTokenDays;

    public JwtService(
            @Value("${security.jwt.secret:barbershop-os-dev-secret-key-change-in-production-32chars}") String secret,
            @Value("${security.jwt.access-token-minutes:480}") long accessTokenMinutes,
            @Value("${security.jwt.refresh-token-days:30}") long refreshTokenDays) {
        this.secretKey = Keys.hmacShaKeyFor(secret.getBytes(StandardCharsets.UTF_8));
        this.accessTokenMinutes = accessTokenMinutes;
        this.refreshTokenDays = refreshTokenDays;
    }

    public String generateRefreshToken() {
        return UUID.randomUUID().toString() + UUID.randomUUID().toString().replace("-", "");
    }

    public long getRefreshTokenDays() {
        return refreshTokenDays;
    }

    public String generateAccessToken(User user) {
        return generateAccessToken(user, null, accessTokenMinutes);
    }

    public String generateImpersonationToken(User target, UUID impersonatorUserId, long minutes) {
        return generateAccessToken(target, impersonatorUserId, minutes);
    }

    private String generateAccessToken(User user, UUID impersonatorUserId, long minutes) {
        Instant now = Instant.now();
        UUID orgId = user.getOrganization() != null ? user.getOrganization().getId() : null;
        UUID branchId = user.getBranch() != null ? user.getBranch().getId() : null;
        UUID customerId = user.getCustomer() != null ? user.getCustomer().getId() : null;

        var builder = Jwts.builder()
                .subject(user.getId().toString())
                .claim("email", user.getEmail())
                .claim("role", user.getRole())
                .claim("organizationId", orgId != null ? orgId.toString() : null)
                .claim("branchId", branchId != null ? branchId.toString() : null)
                .claim("customerId", customerId != null ? customerId.toString() : null)
                .issuedAt(Date.from(now))
                .expiration(Date.from(now.plus(minutes, ChronoUnit.MINUTES)))
                .signWith(secretKey);

        if (impersonatorUserId != null) {
            builder.claim("impersonatorUserId", impersonatorUserId.toString());
            builder.claim("supportSession", true);
        }

        return builder.compact();
    }

    public Claims parseToken(String token) {
        return Jwts.parser()
                .verifyWith(secretKey)
                .build()
                .parseSignedClaims(token)
                .getPayload();
    }

    public boolean isTokenValid(String token) {
        try {
            Claims claims = parseToken(token);
            return claims.getExpiration().after(new Date());
        } catch (Exception ex) {
            return false;
        }
    }
}
