package com.barbershop.platform;

import com.barbershop.audit.AuditLogRepository;
import com.barbershop.identity.AuthService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.client.TestRestTemplate;
import org.springframework.core.ParameterizedTypeReference;
import org.springframework.http.*;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.web.client.HttpClientErrorException;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;

import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT, properties = {
        "spring.autoconfigure.exclude=org.springframework.boot.autoconfigure.data.redis.RedisAutoConfiguration"
})
@Testcontainers(disabledWithoutDocker = true)
class PlatformTenantIntegrationTest {

    @Container
    static PostgreSQLContainer<?> postgres = new PostgreSQLContainer<>("postgres:16-alpine")
            .withDatabaseName("barbershop_platform_test")
            .withUsername("test")
            .withPassword("test");

    @DynamicPropertySource
    static void configureProperties(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", postgres::getJdbcUrl);
        registry.add("spring.datasource.username", postgres::getUsername);
        registry.add("spring.datasource.password", postgres::getPassword);
        registry.add("spring.data.redis.host", () -> "localhost");
        registry.add("spring.data.redis.port", () -> "6379");
    }

    @Autowired
    private TestRestTemplate rest;

    @Autowired
    private AuditLogRepository auditLogRepository;

    @Test
    void superAdminCanManageTenants_orgAdminDenied() {
        AuthService.AuthResponse superAdmin = login("superadmin@barbershop.et", "password123");
        HttpHeaders superHeaders = bearerHeaders(superAdmin.getToken());

        ResponseEntity<List<PlatformTenantService.TenantSummary>> listResponse = rest.exchange(
                "/platform/tenants",
                HttpMethod.GET,
                new HttpEntity<>(superHeaders),
                new ParameterizedTypeReference<>() {});

        assertEquals(HttpStatus.OK, listResponse.getStatusCode());
        assertNotNull(listResponse.getBody());
        assertFalse(listResponse.getBody().isEmpty());

        String unique = UUID.randomUUID().toString().substring(0, 8);
        CreateTenantRequest createRequest = new CreateTenantRequest();
        createRequest.setOrganizationName("Test Shop " + unique);
        createRequest.setBranchName("Main Branch");
        createRequest.setArea("Bole");
        createRequest.setOwnerEmail("owner-" + unique + "@test.et");
        createRequest.setOwnerPassword("password123");

        ResponseEntity<PlatformTenantService.TenantDetail> createResponse = rest.exchange(
                "/platform/tenants",
                HttpMethod.POST,
                new HttpEntity<>(createRequest, superHeaders),
                PlatformTenantService.TenantDetail.class);

        assertEquals(HttpStatus.CREATED, createResponse.getStatusCode());
        assertNotNull(createResponse.getBody());
        UUID orgId = createResponse.getBody().getSummary().getOrganizationId();
        assertEquals("TRIAL", createResponse.getBody().getSummary().getStatus());

        assertTrue(auditLogRepository.findTop100ByActionStartingWithOrderByCreatedAtDesc("PLATFORM_").stream()
                .anyMatch(entry -> "PLATFORM_TENANT_CREATED".equals(entry.getAction())
                        && orgId.toString().equals(entry.getEntityId())));

        AuthService.AuthResponse owner = login("owner-" + unique + "@test.et", "password123");
        assertNotNull(owner.getRefreshToken());
        String ownerAccessToken = owner.getToken();
        String ownerRefreshToken = owner.getRefreshToken();

        UpdateSubscriptionRequest patch = new UpdateSubscriptionRequest();
        patch.setStatus("SUSPENDED");

        ResponseEntity<PlatformTenantService.TenantDetail> patchResponse = rest.exchange(
                "/platform/tenants/" + orgId + "/subscription",
                HttpMethod.PATCH,
                new HttpEntity<>(patch, superHeaders),
                PlatformTenantService.TenantDetail.class);

        assertEquals(HttpStatus.OK, patchResponse.getStatusCode());
        assertEquals("SUSPENDED", patchResponse.getBody().getSummary().getStatus());

        HttpEntity<Map<String, String>> refreshEntity = new HttpEntity<>(Map.of("refreshToken", ownerRefreshToken));
        HttpClientErrorException refreshError = assertThrows(HttpClientErrorException.class, () ->
                rest.postForEntity("/auth/refresh", refreshEntity, AuthService.AuthResponse.class));
        assertEquals(HttpStatus.CONFLICT, refreshError.getStatusCode());

        HttpHeaders ownerHeaders = bearerHeaders(ownerAccessToken);
        HttpClientErrorException apiError = assertThrows(HttpClientErrorException.class, () ->
                rest.exchange("/admin/erp/context", HttpMethod.GET, new HttpEntity<>(ownerHeaders), Map.class));
        assertEquals(HttpStatus.CONFLICT, apiError.getStatusCode());

        HttpClientErrorException loginAfterSuspend = assertThrows(HttpClientErrorException.class, () ->
                login("owner-" + unique + "@test.et", "password123"));
        assertEquals(HttpStatus.CONFLICT, loginAfterSuspend.getStatusCode());

        AuthService.AuthResponse orgAdmin = login("admin@kemekem.et", "password123");
        HttpHeaders orgAdminHeaders = bearerHeaders(orgAdmin.getToken());
        HttpClientErrorException forbidden = assertThrows(HttpClientErrorException.class, () ->
                rest.exchange("/platform/tenants", HttpMethod.GET, new HttpEntity<>(orgAdminHeaders), List.class));
        assertEquals(HttpStatus.FORBIDDEN, forbidden.getStatusCode());
    }

    private AuthService.AuthResponse login(String email, String password) {
        Map<String, String> body = Map.of("email", email, "password", password);
        ResponseEntity<AuthService.AuthResponse> response = rest.postForEntity("/auth/login", body, AuthService.AuthResponse.class);
        assertEquals(HttpStatus.OK, response.getStatusCode());
        return response.getBody();
    }

    private HttpHeaders bearerHeaders(String token) {
        HttpHeaders headers = new HttpHeaders();
        headers.setBearerAuth(token);
        headers.setContentType(MediaType.APPLICATION_JSON);
        return headers;
    }
}
