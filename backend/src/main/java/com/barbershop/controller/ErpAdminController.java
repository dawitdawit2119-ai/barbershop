package com.barbershop.controller;

import com.barbershop.domain.Branch;
import com.barbershop.domain.InventoryItem;
import com.barbershop.erp.ErpAdminService;
import com.barbershop.security.AuthenticatedUser;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/admin/erp")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class ErpAdminController {

    private final ErpAdminService erpAdminService;

    @GetMapping("/context")
    public ResponseEntity<ErpAdminService.ErpContext> getContext(@AuthenticationPrincipal AuthenticatedUser user) {
        return ResponseEntity.ok(erpAdminService.getContext(user));
    }

    @GetMapping("/users")
    public ResponseEntity<List<ErpAdminService.UserSummary>> listUsers(@AuthenticationPrincipal AuthenticatedUser user) {
        return ResponseEntity.ok(erpAdminService.listUsers(user));
    }

    @PostMapping("/users")
    public ResponseEntity<ErpAdminService.UserSummary> createUser(
            @AuthenticationPrincipal AuthenticatedUser user,
            @RequestBody ErpAdminService.UpsertUserRequest request) {
        return ResponseEntity.ok(erpAdminService.createUser(user, request));
    }

    @PostMapping("/users/invite")
    public ResponseEntity<ErpAdminService.UserSummary> inviteUser(
            @AuthenticationPrincipal AuthenticatedUser user,
            @RequestBody ErpAdminService.UpsertUserRequest request) {
        return ResponseEntity.ok(erpAdminService.inviteUser(user, request));
    }

    @PostMapping("/users/{userId}/invite")
    public ResponseEntity<ErpAdminService.UserSummary> resendInvite(
            @AuthenticationPrincipal AuthenticatedUser user,
            @PathVariable UUID userId) {
        return ResponseEntity.ok(erpAdminService.resendInvite(user, userId));
    }

    @PutMapping("/users/{userId}")
    public ResponseEntity<ErpAdminService.UserSummary> updateUser(
            @AuthenticationPrincipal AuthenticatedUser user,
            @PathVariable UUID userId,
            @RequestBody ErpAdminService.UpsertUserRequest request) {
        return ResponseEntity.ok(erpAdminService.updateUser(user, userId, request));
    }

    @GetMapping("/roles")
    public ResponseEntity<List<ErpAdminService.RoleSummary>> listRoles(@AuthenticationPrincipal AuthenticatedUser user) {
        return ResponseEntity.ok(erpAdminService.listRoles(user));
    }

    @PostMapping("/roles")
    public ResponseEntity<ErpAdminService.RoleSummary> createRole(
            @AuthenticationPrincipal AuthenticatedUser user,
            @RequestBody ErpAdminService.UpsertRoleRequest request) {
        return ResponseEntity.ok(erpAdminService.createRole(user, request));
    }

    @PutMapping("/roles/{roleId}")
    public ResponseEntity<ErpAdminService.RoleSummary> updateRole(
            @AuthenticationPrincipal AuthenticatedUser user,
            @PathVariable UUID roleId,
            @RequestBody ErpAdminService.UpsertRoleRequest request) {
        return ResponseEntity.ok(erpAdminService.updateRole(user, roleId, request));
    }

    @DeleteMapping("/roles/{roleId}")
    public ResponseEntity<Void> deleteRole(
            @AuthenticationPrincipal AuthenticatedUser user,
            @PathVariable UUID roleId) {
        erpAdminService.deleteRole(user, roleId);
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/branches")
    public ResponseEntity<List<ErpAdminService.BranchSummary>> listBranches(@AuthenticationPrincipal AuthenticatedUser user) {
        List<ErpAdminService.BranchSummary> branches = erpAdminService.listBranchesForUser(user).stream()
                .map(erpAdminService::toBranchSummary)
                .toList();
        return ResponseEntity.ok(branches);
    }

    @PostMapping("/branches")
    public ResponseEntity<ErpAdminService.BranchSummary> createBranch(
            @AuthenticationPrincipal AuthenticatedUser user,
            @RequestBody ErpAdminService.UpsertBranchRequest request) {
        return ResponseEntity.ok(erpAdminService.createBranch(user, request));
    }

    @PutMapping("/branches/{branchId}")
    public ResponseEntity<ErpAdminService.BranchSummary> updateBranch(
            @AuthenticationPrincipal AuthenticatedUser user,
            @PathVariable UUID branchId,
            @RequestBody ErpAdminService.UpsertBranchRequest request) {
        return ResponseEntity.ok(erpAdminService.updateBranch(user, branchId, request));
    }

    @PostMapping("/branches/{branchId}/inventory")
    public ResponseEntity<InventoryItem> createInventory(
            @AuthenticationPrincipal AuthenticatedUser user,
            @PathVariable UUID branchId,
            @RequestBody ErpAdminService.CreateInventoryRequest request) {
        return ResponseEntity.ok(erpAdminService.createInventory(user, branchId, request));
    }

    @PatchMapping("/inventory/{itemId}")
    public ResponseEntity<InventoryItem> updateInventory(
            @AuthenticationPrincipal AuthenticatedUser user,
            @PathVariable UUID itemId,
            @RequestBody ErpAdminService.UpdateInventoryRequest request) {
        return ResponseEntity.ok(erpAdminService.updateInventory(user, itemId, request));
    }
}
