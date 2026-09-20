package com.barbershop.erp;

import com.barbershop.identity.User;
import com.barbershop.identity.UserRepository;
import com.barbershop.security.AuthenticatedUser;
import lombok.RequiredArgsConstructor;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class ErpPermissionService {

    private final ErpRoleRepository erpRoleRepository;
    private final ErpPermissionRepository erpPermissionRepository;
    private final UserRepository userRepository;

    @Transactional(readOnly = true)
    public Set<String> resolvePermissions(AuthenticatedUser user) {
        User entity = userRepository.findById(user.getUserId())
                .orElseThrow(() -> new AccessDeniedException("User not found"));

        if (entity.getErpRole() != null) {
            return entity.getErpRole().getPermissions().stream()
                    .map(ErpPermission::getCode)
                    .collect(Collectors.toCollection(LinkedHashSet::new));
        }

        return erpRoleRepository.findByCodeAndOrganizationIsNull(entity.getRole())
                .map(role -> role.getPermissions().stream()
                        .map(ErpPermission::getCode)
                        .collect(Collectors.toCollection(LinkedHashSet::new)))
                .orElseGet(LinkedHashSet::new);
    }

    public void requirePermission(AuthenticatedUser user, String permission) {
        Set<String> permissions = resolvePermissions(user);
        if (!permissions.contains(permission)) {
            throw new AccessDeniedException("Missing permission: " + permission);
        }
    }

    public boolean hasPermission(AuthenticatedUser user, String permission) {
        return resolvePermissions(user).contains(permission);
    }

    @Transactional(readOnly = true)
    public List<ErpPermission> listAllPermissions() {
        return erpPermissionRepository.findAll().stream()
                .sorted((a, b) -> {
                    int moduleCompare = a.getModule().compareToIgnoreCase(b.getModule());
                    return moduleCompare != 0 ? moduleCompare : a.getLabel().compareToIgnoreCase(b.getLabel());
                })
                .toList();
    }

    @Transactional(readOnly = true)
    public ErpRole resolveRoleForUser(User user) {
        if (user.getErpRole() != null) {
            return user.getErpRole();
        }
        return erpRoleRepository.findByCodeAndOrganizationIsNull(user.getRole()).orElse(null);
    }
}
