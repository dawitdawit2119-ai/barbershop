package com.barbershop.erp;

import com.barbershop.domain.Barber;
import com.barbershop.domain.Branch;
import com.barbershop.domain.InventoryItem;
import com.barbershop.domain.Organization;
import com.barbershop.identity.PasswordResetService;
import com.barbershop.identity.User;
import com.barbershop.identity.UserRepository;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.repository.BarberRepository;
import com.barbershop.repository.BranchRepository;
import com.barbershop.repository.InventoryItemRepository;
import com.barbershop.security.AuthenticatedUser;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.util.*;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class ErpAdminService {

    private final ErpPermissionService erpPermissionService;
    private final ErpRoleRepository erpRoleRepository;
    private final ErpPermissionRepository erpPermissionRepository;
    private final UserRepository userRepository;
    private final BranchRepository branchRepository;
    private final BarberRepository barberRepository;
    private final InventoryItemRepository inventoryItemRepository;
    private final PasswordEncoder passwordEncoder;
    private final TenantAccessService tenantAccessService;
    private final com.barbershop.service.SaasSubscriptionService saasSubscriptionService;
    private final PasswordResetService passwordResetService;

    @Data
    @Builder
    public static class ErpContext {
        private OrganizationSummary organization;
        private UserSummary currentUser;
        private Set<String> permissions;
        private List<RoleSummary> roles;
        private List<BranchSummary> branches;
        private List<PermissionSummary> permissionCatalog;
        private SubscriptionSummary subscription;
    }

    @Data
    @Builder
    public static class OrganizationSummary {
        private UUID id;
        private String name;
    }

    @Data
    @Builder
    public static class SubscriptionSummary {
        private String planName;
        private String status;
        private int activeBranches;
        private int maxBranches;
        private int activeBarbers;
        private int maxBarbers;
    }

    @Data
    @Builder
    public static class UserSummary {
        private UUID id;
        private String email;
        private String displayName;
        private String role;
        private UUID roleId;
        private String roleName;
        private UUID branchId;
        private String branchName;
        private UUID barberId;
        private boolean active;
    }

    @Data
    @Builder
    public static class RoleSummary {
        private UUID id;
        private String code;
        private String name;
        private String description;
        private boolean system;
        private Set<String> permissions;
    }

    @Data
    @Builder
    public static class BranchSummary {
        private UUID id;
        private String name;
        private String area;
        private String locationCity;
        private int chairsCount;
        private boolean active;
        private BigDecimal latitude;
        private BigDecimal longitude;
    }

    @Data
    @Builder
    public static class PermissionSummary {
        private String code;
        private String module;
        private String label;
        private String description;
    }

    @Data
    public static class UpsertUserRequest {
        private String email;
        private String password;
        private String displayName;
        private UUID roleId;
        private UUID branchId;
        private UUID barberId;
        private Boolean active;
        /** When true, clears the user's branch assignment. */
        private Boolean clearBranch;
        /** When true, clears the user's barber profile link. */
        private Boolean clearBarber;
    }

    @Data
    public static class UpsertRoleRequest {
        private String name;
        private String description;
        private List<String> permissionCodes;
    }

    @Data
    public static class UpsertBranchRequest {
        private String name;
        private String area;
        private String locationCity;
        private Integer chairsCount;
        private BigDecimal latitude;
        private BigDecimal longitude;
        private Boolean active;
        /** When true, clears latitude and longitude. */
        private Boolean clearCoordinates;
    }

    @Data
    public static class UpdateInventoryRequest {
        private Integer quantity;
        private Integer minThreshold;
        private BigDecimal priceEtb;
    }

    @Data
    public static class CreateInventoryRequest {
        private String name;
        private String category;
        private Integer quantity;
        private String unit;
        private Integer minThreshold;
        private BigDecimal priceEtb;
    }

    @Transactional(readOnly = true)
    public ErpContext getContext(AuthenticatedUser authUser) {
        User user = requireOrgUser(authUser);
        Organization org = user.getOrganization();
        Set<String> permissions = erpPermissionService.resolvePermissions(authUser);

        List<BranchSummary> branches = listBranchesForUser(authUser).stream()
                .map(this::toBranchSummary)
                .toList();

        List<RoleSummary> roles = listAssignableRoles(authUser).stream()
                .map(this::toRoleSummary)
                .toList();

        List<PermissionSummary> permissionCatalog = erpPermissionService.listAllPermissions().stream()
                .map(p -> PermissionSummary.builder()
                        .code(p.getCode())
                        .module(p.getModule())
                        .label(p.getLabel())
                        .description(p.getDescription())
                        .build())
                .toList();

        ErpRole activeRole = erpPermissionService.resolveRoleForUser(user);

        com.barbershop.service.SaasSubscriptionService.SubscriptionSnapshot sub =
                saasSubscriptionService.getSubscription(org.getId());

        return ErpContext.builder()
                .organization(OrganizationSummary.builder()
                        .id(org.getId())
                        .name(org.getName())
                        .build())
                .currentUser(toUserSummary(user, activeRole))
                .permissions(permissions)
                .roles(roles)
                .branches(branches)
                .permissionCatalog(permissionCatalog)
                .subscription(SubscriptionSummary.builder()
                        .planName(sub.getPlanName())
                        .status(sub.getStatus())
                        .activeBranches(sub.getActiveBranches())
                        .maxBranches(sub.getMaxBranches())
                        .activeBarbers(sub.getActiveBarbers())
                        .maxBarbers(sub.getMaxBarbers())
                        .build())
                .build();
    }

    @Transactional(readOnly = true)
    public List<UserSummary> listUsers(AuthenticatedUser authUser) {
        erpPermissionService.requirePermission(authUser, "users.view");
        User actor = requireOrgUser(authUser);
        return userRepository.findByOrganizationIdOrderByEmailAsc(actor.getOrganization().getId()).stream()
                .map(u -> toUserSummary(u, erpPermissionService.resolveRoleForUser(u)))
                .toList();
    }

    @Transactional
    public UserSummary createUser(AuthenticatedUser authUser, UpsertUserRequest request) {
        erpPermissionService.requirePermission(authUser, "users.manage");
        User actor = requireOrgUser(authUser);

        ErpRole role = erpRoleRepository.findById(request.getRoleId())
                .orElseThrow(() -> new IllegalArgumentException("Role not found"));
        assertRoleAssignable(actor, role);

        Branch branch = null;
        if (request.getBranchId() != null) {
            branch = requireBranchInOrg(actor.getOrganization().getId(), request.getBranchId());
        }

        Barber barber = null;
        if (request.getBarberId() != null) {
            barber = requireBarberInOrg(actor.getOrganization().getId(), request.getBarberId());
            if (branch != null && barber.getBranch() != null
                    && !barber.getBranch().getId().equals(branch.getId())) {
                throw new IllegalArgumentException("Barber must belong to the selected branch");
            }
            if (branch == null) {
                branch = barber.getBranch();
            }
        }

        if (userRepository.findByEmail(request.getEmail()).isPresent()) {
            throw new IllegalArgumentException("Email already in use");
        }

        String password = request.getPassword();
        if (password == null || password.isBlank() || password.length() < 8) {
            throw new IllegalArgumentException("Password must be at least 8 characters");
        }

        User user = User.builder()
                .organization(actor.getOrganization())
                .branch(branch)
                .barber(barber)
                .erpRole(role)
                .displayName(request.getDisplayName())
                .email(request.getEmail().trim().toLowerCase(Locale.ROOT))
                .passwordHash(passwordEncoder.encode(password))
                .role(role.getCode())
                .isActive(true)
                .build();

        return toUserSummary(userRepository.save(user), role);
    }

    /**
     * Creates a staff account with a random password and emails a set-password invite link.
     */
    @Transactional
    public UserSummary inviteUser(AuthenticatedUser authUser, UpsertUserRequest request) {
        erpPermissionService.requirePermission(authUser, "users.manage");
        User actor = requireOrgUser(authUser);

        if (request.getEmail() == null || request.getEmail().isBlank()) {
            throw new IllegalArgumentException("Email is required");
        }
        if (request.getDisplayName() == null || request.getDisplayName().isBlank()) {
            throw new IllegalArgumentException("Display name is required");
        }
        if (request.getRoleId() == null) {
            throw new IllegalArgumentException("Role is required");
        }

        ErpRole role = erpRoleRepository.findById(request.getRoleId())
                .orElseThrow(() -> new IllegalArgumentException("Role not found"));
        assertRoleAssignable(actor, role);

        Branch branch = null;
        if (request.getBranchId() != null) {
            branch = requireBranchInOrg(actor.getOrganization().getId(), request.getBranchId());
        }

        Barber barber = null;
        if (request.getBarberId() != null) {
            barber = requireBarberInOrg(actor.getOrganization().getId(), request.getBarberId());
            if (branch != null && barber.getBranch() != null
                    && !barber.getBranch().getId().equals(branch.getId())) {
                throw new IllegalArgumentException("Barber must belong to the selected branch");
            }
            if (branch == null) {
                branch = barber.getBranch();
            }
        }

        String email = request.getEmail().trim().toLowerCase(Locale.ROOT);
        if (userRepository.findByEmail(email).isPresent()) {
            throw new IllegalArgumentException("Email already in use");
        }

        String temporaryPassword = UUID.randomUUID().toString().replace("-", "") + "Aa1!";
        User user = User.builder()
                .organization(actor.getOrganization())
                .branch(branch)
                .barber(barber)
                .erpRole(role)
                .displayName(request.getDisplayName().trim())
                .email(email)
                .passwordHash(passwordEncoder.encode(temporaryPassword))
                .role(role.getCode())
                .isActive(true)
                .build();

        User saved = userRepository.save(user);
        passwordResetService.sendStaffInvite(saved);
        return toUserSummary(saved, role);
    }

    /** Re-sends the set-password invite email for an existing org staff user. */
    @Transactional
    public UserSummary resendInvite(AuthenticatedUser authUser, UUID userId) {
        erpPermissionService.requirePermission(authUser, "users.manage");
        User actor = requireOrgUser(authUser);
        User user = requireUserInOrg(actor, userId);
        if (!Boolean.TRUE.equals(user.getIsActive())) {
            throw new IllegalArgumentException("Cannot invite an inactive user");
        }
        passwordResetService.sendStaffInvite(user);
        return toUserSummary(user, erpPermissionService.resolveRoleForUser(user));
    }

    @Transactional
    public UserSummary updateUser(AuthenticatedUser authUser, UUID userId, UpsertUserRequest request) {
        erpPermissionService.requirePermission(authUser, "users.manage");
        User actor = requireOrgUser(authUser);
        User user = requireUserInOrg(actor, userId);

        if (request.getRoleId() != null) {
            ErpRole role = erpRoleRepository.findById(request.getRoleId())
                    .orElseThrow(() -> new IllegalArgumentException("Role not found"));
            assertRoleAssignable(actor, role);
            user.setErpRole(role);
            user.setRole(role.getCode());
        }

        if (Boolean.TRUE.equals(request.getClearBranch())) {
            user.setBranch(null);
        } else if (request.getBranchId() != null) {
            user.setBranch(requireBranchInOrg(actor.getOrganization().getId(), request.getBranchId()));
        }

        if (Boolean.TRUE.equals(request.getClearBarber())) {
            user.setBarber(null);
        } else if (request.getBarberId() != null) {
            Barber barber = requireBarberInOrg(actor.getOrganization().getId(), request.getBarberId());
            if (user.getBranch() != null && barber.getBranch() != null
                    && !barber.getBranch().getId().equals(user.getBranch().getId())) {
                throw new IllegalArgumentException("Barber must belong to the user's branch");
            }
            user.setBarber(barber);
        }

        if (request.getDisplayName() != null) {
            user.setDisplayName(request.getDisplayName());
        }

        if (request.getActive() != null) {
            user.setIsActive(request.getActive());
        }

        if (request.getPassword() != null && !request.getPassword().isBlank()) {
            if (request.getPassword().length() < 8) {
                throw new IllegalArgumentException("Password must be at least 8 characters");
            }
            user.setPasswordHash(passwordEncoder.encode(request.getPassword()));
        }

        return toUserSummary(userRepository.save(user), erpPermissionService.resolveRoleForUser(user));
    }

    @Transactional(readOnly = true)
    public List<RoleSummary> listRoles(AuthenticatedUser authUser) {
        erpPermissionService.requirePermission(authUser, "roles.view");
        return listAssignableRoles(authUser).stream().map(this::toRoleSummary).toList();
    }

    @Transactional
    public RoleSummary createRole(AuthenticatedUser authUser, UpsertRoleRequest request) {
        erpPermissionService.requirePermission(authUser, "roles.manage");
        User actor = requireOrgUser(authUser);

        String code = slugify(request.getName());

        Set<ErpPermission> permissions = resolvePermissionEntities(request.getPermissionCodes());

        ErpRole role = ErpRole.builder()
                .organization(actor.getOrganization())
                .code(code)
                .name(request.getName())
                .description(request.getDescription())
                .isSystem(false)
                .isActive(true)
                .permissions(permissions)
                .build();

        return toRoleSummary(erpRoleRepository.save(role));
    }

    @Transactional
    public RoleSummary updateRole(AuthenticatedUser authUser, UUID roleId, UpsertRoleRequest request) {
        erpPermissionService.requirePermission(authUser, "roles.manage");
        User actor = requireOrgUser(authUser);
        ErpRole role = requireEditableRole(actor, roleId);

        if (request.getName() != null && !request.getName().isBlank()) {
            role.setName(request.getName());
        }
        if (request.getDescription() != null) {
            role.setDescription(request.getDescription());
        }
        if (request.getPermissionCodes() != null) {
            role.setPermissions(resolvePermissionEntities(request.getPermissionCodes()));
        }

        return toRoleSummary(erpRoleRepository.save(role));
    }

    @Transactional
    public void deleteRole(AuthenticatedUser authUser, UUID roleId) {
        erpPermissionService.requirePermission(authUser, "roles.manage");
        User actor = requireOrgUser(authUser);
        ErpRole role = requireEditableRole(actor, roleId);
        if (Boolean.TRUE.equals(role.getIsSystem())) {
            throw new IllegalArgumentException("System roles cannot be deleted");
        }
        role.setIsActive(false);
        erpRoleRepository.save(role);
    }

    @Transactional(readOnly = true)
    public List<Branch> listBranchesForUser(AuthenticatedUser authUser) {
        User user = requireOrgUser(authUser);
        UUID orgId = user.getOrganization().getId();

        if (user.getBranch() != null && "BRANCH_MANAGER".equals(user.getRole())) {
            return List.of(user.getBranch());
        }

        // Include inactive branches so owners/admins can reactivate them in ERP.
        return branchRepository.findByOrganizationId(orgId);
    }

    @Transactional
    public BranchSummary createBranch(AuthenticatedUser authUser, UpsertBranchRequest request) {
        erpPermissionService.requirePermission(authUser, "branches.manage");
        User actor = requireOrgUser(authUser);
        saasSubscriptionService.assertCanCreateBranch(actor.getOrganization().getId());

        Branch branch = Branch.builder()
                .organization(actor.getOrganization())
                .name(request.getName())
                .area(request.getArea())
                .locationCity(request.getLocationCity() != null ? request.getLocationCity() : "Addis Ababa")
                .chairsCount(request.getChairsCount() != null ? request.getChairsCount() : 4)
                .latitude(request.getLatitude())
                .longitude(request.getLongitude())
                .isActive(true)
                .build();

        return toBranchSummary(branchRepository.save(branch));
    }

    @Transactional
    public BranchSummary updateBranch(AuthenticatedUser authUser, UUID branchId, UpsertBranchRequest request) {
        erpPermissionService.requirePermission(authUser, "branches.manage");
        User actor = requireOrgUser(authUser);
        Branch branch = requireBranchInOrg(actor.getOrganization().getId(), branchId);

        if (request.getName() != null) branch.setName(request.getName());
        if (request.getArea() != null) branch.setArea(request.getArea());
        if (request.getLocationCity() != null) branch.setLocationCity(request.getLocationCity());
        if (request.getChairsCount() != null) branch.setChairsCount(request.getChairsCount());
        if (Boolean.TRUE.equals(request.getClearCoordinates())) {
            branch.setLatitude(null);
            branch.setLongitude(null);
        } else {
            if (request.getLatitude() != null) branch.setLatitude(request.getLatitude());
            if (request.getLongitude() != null) branch.setLongitude(request.getLongitude());
        }
        if (request.getActive() != null) branch.setIsActive(request.getActive());

        return toBranchSummary(branchRepository.save(branch));
    }

    @Transactional
    public InventoryItem createInventory(AuthenticatedUser authUser, UUID branchId, CreateInventoryRequest request) {
        erpPermissionService.requirePermission(authUser, "inventory.manage");
        User actor = requireOrgUser(authUser);
        Branch branch = requireBranchInOrg(actor.getOrganization().getId(), branchId);

        if (request.getName() == null || request.getName().isBlank()) {
            throw new IllegalArgumentException("Inventory item name is required");
        }

        InventoryItem item = InventoryItem.builder()
                .branch(branch)
                .name(request.getName().trim())
                .category(request.getCategory() != null && !request.getCategory().isBlank()
                        ? request.getCategory().trim().toUpperCase(Locale.ROOT)
                        : "PRODUCT")
                .quantity(request.getQuantity() != null ? request.getQuantity() : 0)
                .unit(request.getUnit() != null && !request.getUnit().isBlank() ? request.getUnit().trim() : "pcs")
                .minThreshold(request.getMinThreshold() != null ? request.getMinThreshold() : 5)
                .priceEtb(request.getPriceEtb() != null ? request.getPriceEtb() : BigDecimal.ZERO)
                .build();

        return inventoryItemRepository.save(item);
    }

    @Transactional
    public InventoryItem updateInventory(AuthenticatedUser authUser, UUID itemId, UpdateInventoryRequest request) {
        erpPermissionService.requirePermission(authUser, "inventory.manage");
        User actor = requireOrgUser(authUser);
        InventoryItem item = inventoryItemRepository.findById(itemId)
                .orElseThrow(() -> new IllegalArgumentException("Inventory item not found"));
        requireBranchInOrg(actor.getOrganization().getId(), item.getBranch().getId());

        if (request.getQuantity() != null) item.setQuantity(request.getQuantity());
        if (request.getMinThreshold() != null) item.setMinThreshold(request.getMinThreshold());
        if (request.getPriceEtb() != null) item.setPriceEtb(request.getPriceEtb());

        return inventoryItemRepository.save(item);
    }

    public void assertBranchAccess(AuthenticatedUser authUser, UUID branchId) {
        tenantAccessService.requireBranchAccess(authUser, branchId);
    }

    private List<ErpRole> listAssignableRoles(User actor) {
        List<ErpRole> systemRoles = erpRoleRepository.findByOrganizationIsNullAndIsActiveTrue().stream()
                .filter(r -> !"CUSTOMER".equals(r.getCode()) && !"BARBER".equals(r.getCode()))
                .toList();
        List<ErpRole> customRoles = erpRoleRepository.findByOrganizationIdAndIsActiveTrue(actor.getOrganization().getId());
        List<ErpRole> combined = new ArrayList<>(systemRoles);
        combined.addAll(customRoles);
        return combined;
    }

    private List<ErpRole> listAssignableRoles(AuthenticatedUser authUser) {
        return listAssignableRoles(requireOrgUser(authUser));
    }

    private Set<ErpPermission> resolvePermissionEntities(List<String> codes) {
        if (codes == null || codes.isEmpty()) {
            return new HashSet<>();
        }
        return codes.stream()
                .map(code -> erpPermissionRepository.findById(code)
                        .orElseThrow(() -> new IllegalArgumentException("Unknown permission: " + code)))
                .collect(Collectors.toSet());
    }

    private User requireOrgUser(AuthenticatedUser authUser) {
        User user = userRepository.findById(authUser.getUserId())
                .orElseThrow(() -> new AccessDeniedException("User not found"));
        if (user.getOrganization() == null) {
            throw new AccessDeniedException("Organization context required");
        }
        return user;
    }

    private User requireUserInOrg(User actor, UUID userId) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new IllegalArgumentException("User not found"));
        if (user.getOrganization() == null || !user.getOrganization().getId().equals(actor.getOrganization().getId())) {
            throw new AccessDeniedException("User not in organization");
        }
        return user;
    }

    private Branch requireBranchInOrg(UUID orgId, UUID branchId) {
        Branch branch = branchRepository.findById(branchId)
                .orElseThrow(() -> new IllegalArgumentException("Branch not found"));
        if (branch.getOrganization() == null || !branch.getOrganization().getId().equals(orgId)) {
            throw new AccessDeniedException("Branch not in organization");
        }
        return branch;
    }

    private Barber requireBarberInOrg(UUID orgId, UUID barberId) {
        Barber barber = barberRepository.findById(barberId)
                .orElseThrow(() -> new IllegalArgumentException("Barber not found"));
        if (barber.getBranch() == null
                || barber.getBranch().getOrganization() == null
                || !barber.getBranch().getOrganization().getId().equals(orgId)) {
            throw new AccessDeniedException("Barber not in organization");
        }
        return barber;
    }

    private ErpRole requireEditableRole(User actor, UUID roleId) {
        ErpRole role = erpRoleRepository.findById(roleId)
                .orElseThrow(() -> new IllegalArgumentException("Role not found"));
        if (Boolean.TRUE.equals(role.getIsSystem())) {
            if (!"OWNER".equals(actor.getRole())) {
                throw new AccessDeniedException("Only owners can edit system roles");
            }
            return role;
        }
        if (role.getOrganization() == null || !role.getOrganization().getId().equals(actor.getOrganization().getId())) {
            throw new AccessDeniedException("Role not in organization");
        }
        return role;
    }

    private void assertRoleAssignable(User actor, ErpRole role) {
        if (Boolean.TRUE.equals(role.getIsSystem())) {
            return;
        }
        if (role.getOrganization() == null || !role.getOrganization().getId().equals(actor.getOrganization().getId())) {
            throw new AccessDeniedException("Role not assignable");
        }
    }

    private UserSummary toUserSummary(User user, ErpRole role) {
        return UserSummary.builder()
                .id(user.getId())
                .email(user.getEmail())
                .displayName(user.getDisplayName())
                .role(user.getRole())
                .roleId(role != null ? role.getId() : null)
                .roleName(role != null ? role.getName() : user.getRole())
                .branchId(user.getBranch() != null ? user.getBranch().getId() : null)
                .branchName(user.getBranch() != null ? user.getBranch().getName() : null)
                .barberId(user.getBarber() != null ? user.getBarber().getId() : null)
                .active(Boolean.TRUE.equals(user.getIsActive()))
                .build();
    }

    private RoleSummary toRoleSummary(ErpRole role) {
        return RoleSummary.builder()
                .id(role.getId())
                .code(role.getCode())
                .name(role.getName())
                .description(role.getDescription())
                .system(Boolean.TRUE.equals(role.getIsSystem()))
                .permissions(role.getPermissions().stream().map(ErpPermission::getCode).collect(Collectors.toCollection(LinkedHashSet::new)))
                .build();
    }

    public BranchSummary toBranchSummary(Branch branch) {
        return BranchSummary.builder()
                .id(branch.getId())
                .name(branch.getName())
                .area(branch.getArea())
                .locationCity(branch.getLocationCity())
                .chairsCount(branch.getChairsCount())
                .active(Boolean.TRUE.equals(branch.getIsActive()))
                .latitude(branch.getLatitude())
                .longitude(branch.getLongitude())
                .build();
    }

    private String slugify(String input) {
        String slug = input.trim().toUpperCase(Locale.ROOT)
                .replaceAll("[^A-Z0-9]+", "_")
                .replaceAll("^_|_$", "");
        return slug.isBlank() ? "CUSTOM_ROLE" : slug;
    }
}
