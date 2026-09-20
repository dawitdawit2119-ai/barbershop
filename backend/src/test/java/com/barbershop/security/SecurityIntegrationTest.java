package com.barbershop.security;

import com.barbershop.identity.AuthService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.client.TestRestTemplate;
import org.springframework.http.*;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.web.client.HttpClientErrorException;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;

import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT, properties = {
        "spring.autoconfigure.exclude=org.springframework.boot.autoconfigure.data.redis.RedisAutoConfiguration"
})
@Testcontainers(disabledWithoutDocker = true)
class SecurityIntegrationTest {

    @Container
    static PostgreSQLContainer<?> postgres = new PostgreSQLContainer<>("postgres:16-alpine")
            .withDatabaseName("barbershop_security_test")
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

    @Test
    void protectedEndpointsRequireAuthentication() {
        HttpClientErrorException adminError = assertThrows(HttpClientErrorException.class, () ->
                rest.getForEntity("/admin/erp/context", Map.class));
        assertEquals(HttpStatus.UNAUTHORIZED, adminError.getStatusCode());

        HttpClientErrorException platformError = assertThrows(HttpClientErrorException.class, () ->
                rest.getForEntity("/platform/tenants", List.class));
        assertEquals(HttpStatus.FORBIDDEN, platformError.getStatusCode());
    }

    @Test
    void orgAdminCannotAccessPlatformRoutes() {
        AuthService.AuthResponse admin = login("admin@kemekem.et", "password123");
        HttpHeaders headers = bearerHeaders(admin.getToken());

        HttpClientErrorException forbidden = assertThrows(HttpClientErrorException.class, () ->
                rest.exchange("/platform/tenants", HttpMethod.GET, new HttpEntity<>(headers), List.class));
        assertEquals(HttpStatus.FORBIDDEN, forbidden.getStatusCode());
    }

    @Test
    void superAdminCanAccessPlatformRoutes() {
        AuthService.AuthResponse superAdmin = login("superadmin@barbershop.et", "password123");
        HttpHeaders headers = bearerHeaders(superAdmin.getToken());

        ResponseEntity<List> response = rest.exchange(
                "/platform/tenants",
                HttpMethod.GET,
                new HttpEntity<>(headers),
                List.class);

        assertEquals(HttpStatus.OK, response.getStatusCode());
        assertNotNull(response.getBody());
    }

    @Test
    void actuatorHealthIsPublic() {
        ResponseEntity<Map> response = rest.getForEntity("/actuator/health", Map.class);
        assertEquals(HttpStatus.OK, response.getStatusCode());
        assertNotNull(response.getBody());
    }

    @Test
    void prometheusMetricsRequireAdminRole() {
        HttpClientErrorException unauthenticated = assertThrows(HttpClientErrorException.class, () ->
                rest.getForEntity("/actuator/prometheus", String.class));
        assertEquals(HttpStatus.FORBIDDEN, unauthenticated.getStatusCode());

        AuthService.AuthResponse admin = login("admin@kemekem.et", "password123");
        ResponseEntity<String> metrics = rest.exchange(
                "/actuator/prometheus",
                HttpMethod.GET,
                new HttpEntity<>(bearerHeaders(admin.getToken())),
                String.class);
        assertEquals(HttpStatus.OK, metrics.getStatusCode());
        assertTrue(metrics.getBody().contains("jvm_") || metrics.getBody().contains("barbershop_"));
    }

    private AuthService.AuthResponse login(String email, String password) {
        Map<String, String> body = Map.of("email", email, "password", password);
        ResponseEntity<AuthService.AuthResponse> response =
                rest.postForEntity("/auth/login", body, AuthService.AuthResponse.class);
        assertEquals(HttpStatus.OK, response.getStatusCode());
        return response.getBody();
    }

    private HttpHeaders bearerHeaders(String token) {
        HttpHeaders headers = new HttpHeaders();
        headers.setBearerAuth(token);
        return headers;
    }
}
