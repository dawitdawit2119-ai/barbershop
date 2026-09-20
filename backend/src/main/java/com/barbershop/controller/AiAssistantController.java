package com.barbershop.controller;

import com.barbershop.ai.AiToolDescriptor;
import com.barbershop.organization.SecurityUtils;
import com.barbershop.security.AuthenticatedUser;
import com.barbershop.service.AiAssistantService;
import com.barbershop.service.SaasSubscriptionService;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;
import java.util.UUID;

@RestController
@RequestMapping("/ai")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class AiAssistantController {

    private final AiAssistantService aiAssistantService;
    private final SaasSubscriptionService saasSubscriptionService;
    private final com.barbershop.ai.AiLlmClient aiLlmClient;


    @Data
    public static class AiQueryRequest {
        private String prompt;
        private String customerPhone;
        private UUID branchId;
        private UUID customerId;
    }

    @Data
    @Builder
    public static class AiQueryResponse {
        private String answer;
        /** Always keyword (or future llm) — never claim LLM when disabled. */
        private String planner;
        private List<String> availableTools;
    }

    @GetMapping("/tools")
    public ResponseEntity<List<AiToolDescriptor>> tools() {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        assertAiFeature(user);
        return ResponseEntity.ok(aiAssistantService.toolsFor(user));
    }

    @PostMapping("/barber-query")
    public ResponseEntity<AiQueryResponse> queryBarberAssistant(@RequestBody AiQueryRequest request) {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        assertAiFeature(user);
        String answer = aiAssistantService.queryBarberAssistant(
                request.getPrompt(),
                request.getCustomerPhone(),
                user,
                request.getBranchId());
        return ResponseEntity.ok(response(user, answer));
    }

    @PostMapping("/owner-query")
    public ResponseEntity<AiQueryResponse> queryOwnerAssistant(@RequestBody AiQueryRequest request) {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        assertAiFeature(user);
        String answer = aiAssistantService.ask(
                request.getPrompt(),
                user,
                request.getBranchId(),
                request.getCustomerPhone(),
                request.getCustomerId());
        return ResponseEntity.ok(response(user, answer));
    }

    private AiQueryResponse response(AuthenticatedUser user, String answer) {
        List<AiToolDescriptor> tools = aiAssistantService.toolsFor(user);
        return AiQueryResponse.builder()
                .answer(answer)
                .planner(aiLlmClient.isEnabled() ? "gemini-llm" : "keyword")
                .availableTools(tools.stream().map(AiToolDescriptor::getName).toList())
                .build();
    }


    private void assertAiFeature(AuthenticatedUser user) {
        if (user.getOrganizationId() != null) {
            saasSubscriptionService.assertFeature(user.getOrganizationId(), "ai");
        }
    }
}
