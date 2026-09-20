package com.barbershop.audit;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.aspectj.lang.JoinPoint;
import org.aspectj.lang.annotation.AfterReturning;
import org.aspectj.lang.annotation.Aspect;
import org.springframework.stereotype.Component;

import java.util.Arrays;

@Aspect
@Component
@RequiredArgsConstructor
@Slf4j
public class AuditAspect {

    private final AuditService auditService;

    @AfterReturning(value = "@annotation(auditable)", returning = "result")
    public void logAudit(JoinPoint joinPoint, Auditable auditable, Object result) {
        try {
            String argsStr = Arrays.toString(joinPoint.getArgs());
            String entityId = result != null ? result.toString() : null;
            auditService.record(auditable.action(), auditable.entityName(), entityId, null, argsStr);
        } catch (Exception e) {
            log.error("Failed to write AOP audit log entry: {}", e.getMessage());
        }
    }
}
