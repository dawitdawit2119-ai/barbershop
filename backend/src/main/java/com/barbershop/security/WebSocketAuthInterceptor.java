package com.barbershop.security;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.messaging.Message;
import org.springframework.messaging.MessageChannel;
import org.springframework.messaging.simp.stomp.StompCommand;
import org.springframework.messaging.simp.stomp.StompHeaderAccessor;
import org.springframework.messaging.support.ChannelInterceptor;
import org.springframework.messaging.support.MessageHeaderAccessor;
import org.springframework.stereotype.Component;

import java.util.UUID;

/**
 * WebSocket auth: CONNECT is allowed without JWT (public queue subscriptions).
 * When a token is supplied it is validated and attached to the session.
 * SUBSCRIBE to non-public destinations requires an authenticated principal.
 */
@Component
@RequiredArgsConstructor
@Slf4j
public class WebSocketAuthInterceptor implements ChannelInterceptor {

    private static final String PUBLIC_QUEUE_PREFIX = "/topic/shop/";

    private final JwtService jwtService;

    @Override
    public Message<?> preSend(Message<?> message, MessageChannel channel) {
        StompHeaderAccessor accessor = MessageHeaderAccessor.getAccessor(message, StompHeaderAccessor.class);
        if (accessor == null) {
            return message;
        }

        if (StompCommand.CONNECT.equals(accessor.getCommand())) {
            attachUserIfTokenPresent(accessor);
            return message;
        }

        if (StompCommand.SUBSCRIBE.equals(accessor.getCommand())) {
            String destination = accessor.getDestination();
            if (destination != null && destination.startsWith(PUBLIC_QUEUE_PREFIX)
                    && destination.endsWith("/queue")) {
                return message;
            }
            if (accessor.getUser() == null) {
                log.warn("WebSocket SUBSCRIBE rejected for protected destination: {}", destination);
                throw new org.springframework.security.access.AccessDeniedException(
                        "Authentication required for this subscription");
            }
        }

        return message;
    }

    private void attachUserIfTokenPresent(StompHeaderAccessor accessor) {
        String token = resolveToken(accessor);
        if (token == null || !jwtService.isTokenValid(token)) {
            return;
        }

        var claims = jwtService.parseToken(token);
        UUID userId = UUID.fromString(claims.getSubject());
        AuthenticatedUser principal = new AuthenticatedUser(
                userId,
                claims.get("email", String.class),
                claims.get("role", String.class),
                parseUuid(claims.get("organizationId", String.class)),
                parseUuid(claims.get("branchId", String.class)),
                parseUuid(claims.get("customerId", String.class)),
                true);
        accessor.setUser(principal);

        UUID organizationId = parseUuid(claims.get("organizationId", String.class));
        if (organizationId != null) {
            TenantContext.setTenantId(organizationId);
        }
    }

    private String resolveToken(StompHeaderAccessor accessor) {
        String authHeader = accessor.getFirstNativeHeader("Authorization");
        if (authHeader != null && authHeader.startsWith("Bearer ")) {
            return authHeader.substring(7);
        }
        return accessor.getFirstNativeHeader("token");
    }

    private UUID parseUuid(String value) {
        if (value == null || value.isBlank()) {
            return null;
        }
        return UUID.fromString(value);
    }
}
