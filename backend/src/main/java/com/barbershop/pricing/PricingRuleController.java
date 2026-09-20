package com.barbershop.pricing;

import com.barbershop.erp.ErpPermissionService;
import com.barbershop.organization.SecurityUtils;
import com.barbershop.security.AuthenticatedUser;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/pricing/rules")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class PricingRuleController {

    private final PricingRuleService pricingRuleService;
    private final ErpPermissionService erpPermissionService;

    @GetMapping
    public ResponseEntity<List<PricingRuleService.PricingRuleDto>> list() {
        AuthenticatedUser user = requireView();
        return ResponseEntity.ok(pricingRuleService.listRules(user));
    }

    @PostMapping
    public ResponseEntity<PricingRuleService.PricingRuleDto> create(
            @RequestBody PricingRuleService.UpsertRequest request) {
        AuthenticatedUser user = requireManage();
        return ResponseEntity.status(HttpStatus.CREATED).body(pricingRuleService.create(user, request));
    }

    @PutMapping("/{ruleId}")
    public ResponseEntity<PricingRuleService.PricingRuleDto> update(
            @PathVariable UUID ruleId,
            @RequestBody PricingRuleService.UpsertRequest request) {
        AuthenticatedUser user = requireManage();
        return ResponseEntity.ok(pricingRuleService.update(user, ruleId, request));
    }

    @DeleteMapping("/{ruleId}")
    public ResponseEntity<Void> delete(@PathVariable UUID ruleId) {
        AuthenticatedUser user = requireManage();
        pricingRuleService.delete(user, ruleId);
        return ResponseEntity.noContent().build();
    }

    private AuthenticatedUser requireView() {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        erpPermissionService.requirePermission(user, "pricing.view");
        return user;
    }

    private AuthenticatedUser requireManage() {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        erpPermissionService.requirePermission(user, "pricing.manage");
        return user;
    }
}
