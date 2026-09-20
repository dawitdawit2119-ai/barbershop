package com.barbershop.marketing;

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
@RequestMapping("/marketing/rules")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class MarketingRuleController {

    private final MarketingRuleService marketingRuleService;
    private final MarketingCampaignService marketingCampaignService;
    private final ErpPermissionService erpPermissionService;

    @GetMapping
    public ResponseEntity<List<MarketingRuleService.MarketingRuleDto>> list() {
        AuthenticatedUser user = requireView();
        return ResponseEntity.ok(marketingRuleService.listRules(user));
    }

    @GetMapping("/catalog")
    public ResponseEntity<MarketingRuleService.CatalogDto> catalog() {
        requireView();
        return ResponseEntity.ok(marketingRuleService.catalog());
    }

    @PostMapping
    public ResponseEntity<MarketingRuleService.MarketingRuleDto> create(
            @RequestBody MarketingRuleService.UpsertRequest request) {
        AuthenticatedUser user = requireManage();
        return ResponseEntity.status(HttpStatus.CREATED).body(marketingRuleService.create(user, request));
    }

    @PutMapping("/{ruleId}")
    public ResponseEntity<MarketingRuleService.MarketingRuleDto> update(
            @PathVariable UUID ruleId,
            @RequestBody MarketingRuleService.UpsertRequest request) {
        AuthenticatedUser user = requireManage();
        return ResponseEntity.ok(marketingRuleService.update(user, ruleId, request));
    }

    @DeleteMapping("/{ruleId}")
    public ResponseEntity<Void> delete(@PathVariable UUID ruleId) {
        AuthenticatedUser user = requireManage();
        marketingRuleService.delete(user, ruleId);
        return ResponseEntity.noContent().build();
    }

    /** Segment → Audience preview for a campaign. */
    @GetMapping("/{ruleId}/audience")
    public ResponseEntity<MarketingCampaignService.AudiencePreview> audience(@PathVariable UUID ruleId) {
        AuthenticatedUser user = requireView();
        return ResponseEntity.ok(marketingCampaignService.previewAudience(user, ruleId));
    }

    /** Audience → Notification → Delivery (immediate run). */
    @PostMapping("/{ruleId}/dispatch")
    public ResponseEntity<MarketingCampaignService.DispatchResult> dispatch(@PathVariable UUID ruleId) {
        AuthenticatedUser user = requireManage();
        return ResponseEntity.ok(marketingCampaignService.dispatchNow(user, ruleId));
    }

    /** Delivery → Analytics (sends + attributed bookings). */
    @GetMapping("/{ruleId}/stats")
    public ResponseEntity<MarketingCampaignService.CampaignStats> stats(@PathVariable UUID ruleId) {
        AuthenticatedUser user = requireView();
        return ResponseEntity.ok(marketingCampaignService.stats(user, ruleId));
    }

    private AuthenticatedUser requireView() {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        erpPermissionService.requirePermission(user, "marketing.view");
        return user;
    }

    private AuthenticatedUser requireManage() {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        erpPermissionService.requirePermission(user, "marketing.manage");
        return user;
    }
}
