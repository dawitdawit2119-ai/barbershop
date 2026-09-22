package com.barbershop.security;

import com.barbershop.service.SaasSubscriptionService;
import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import lombok.RequiredArgsConstructor;
import org.springframework.context.annotation.Lazy;
import org.springframework.http.HttpStatus;
import org.springframework.lang.NonNull;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;
import java.util.Map;
import java.util.Set;

@Component
public class OrgSubscriptionEnforcementFilter extends OncePerRequestFilter {

    private static final Set<String> EXCLUDED_PREFIXES = Set.of(
            "/auth/",
            "/payment/webhook/",
            "/saas/webhook/",
            "/actuator/",
            "/swagger-ui/",
            "/v3/api-docs/"
    );

    private final SaasSubscriptionService saasSubscriptionService;
    private final ObjectMapper objectMapper;

    public OrgSubscriptionEnforcementFilter(@Lazy SaasSubscriptionService saasSubscriptionService, ObjectMapper objectMapper) {
        this.saasSubscriptionService = saasSubscriptionService;
        this.objectMapper = objectMapper;
    }


    @Override
    protected void doFilterInternal(
            @NonNull HttpServletRequest request,
            @NonNull HttpServletResponse response,
            @NonNull FilterChain filterChain) throws ServletException, IOException {

        String path = request.getRequestURI();
        if (shouldSkip(path)) {
            filterChain.doFilter(request, response);
            return;
        }

        Authentication authentication = SecurityContextHolder.getContext().getAuthentication();
        if (authentication != null && authentication.getPrincipal() instanceof AuthenticatedUser user) {
            if (user.getOrganizationId() != null && !"SUPER_ADMIN".equals(user.getRole())) {
                try {
                    saasSubscriptionService.assertOrgCanOperate(user.getOrganizationId());
                } catch (IllegalStateException ex) {
                    response.setStatus(HttpStatus.CONFLICT.value());
                    response.setContentType("application/json");
                    objectMapper.writeValue(response.getOutputStream(), Map.of(
                            "error", "Conflict",
                            "message", ex.getMessage() != null ? ex.getMessage() : "Organization subscription inactive"
                    ));
                    return;
                }
            }
        }

        filterChain.doFilter(request, response);
    }

    private boolean shouldSkip(String path) {
        for (String prefix : EXCLUDED_PREFIXES) {
            if (path.startsWith(prefix)) {
                return true;
            }
        }
        return false;
    }
}
