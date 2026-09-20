package com.barbershop.audit;

import com.barbershop.identity.User;
import com.barbershop.identity.UserRepository;
import com.barbershop.organization.SecurityUtils;
import com.barbershop.security.AuthenticatedUser;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import java.util.UUID;

@Service
@RequiredArgsConstructor
@Slf4j
public class AuditService {

    private final AuditLogRepository auditLogRepository;
    private final UserRepository userRepository;

    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void record(String action, String entityName, String entityId, String oldValues, String newValues) {
        AuthenticatedUser authUser = SecurityUtils.currentUser().orElse(null);

        User userEntity = null;
        String userEmail = "system";
        if (authUser != null) {
            userEmail = authUser.getEmail();
            userEntity = userRepository.findById(authUser.getUserId()).orElse(null);
        }

        AuditLog entry = AuditLog.builder()
                .user(userEntity)
                .userEmail(userEmail)
                .action(action)
                .entityName(entityName)
                .entityId(entityId)
                .oldValues(oldValues)
                .newValues(newValues)
                .build();

        auditLogRepository.save(entry);
        log.info("Audit: {} {} {} by {}", action, entityName, entityId, userEmail);
    }

    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void record(String action, String entityName, UUID entityId, String oldValues, String newValues) {
        record(action, entityName, entityId != null ? entityId.toString() : null, oldValues, newValues);
    }
}
