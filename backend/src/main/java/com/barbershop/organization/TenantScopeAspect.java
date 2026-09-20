package com.barbershop.organization;

import com.barbershop.security.TenantContext;
import jakarta.persistence.EntityManager;
import lombok.RequiredArgsConstructor;
import org.aspectj.lang.annotation.Aspect;
import org.aspectj.lang.annotation.Before;
import org.hibernate.Session;
import org.springframework.stereotype.Component;

import java.util.UUID;

/**
 * Enables Hibernate organization filter on repository calls when tenant context is set.
 */
@Aspect
@Component
@RequiredArgsConstructor
public class TenantScopeAspect {

    private final EntityManager entityManager;

    @Before("execution(* com.barbershop.repository..*(..))")
    public void enableOrganizationFilter() {
        UUID orgId = TenantContext.getTenantId();
        if (orgId == null) {
            return;
        }
        Session session = entityManager.unwrap(Session.class);
        session.enableFilter("organizationFilter").setParameter("orgId", orgId);
    }
}
