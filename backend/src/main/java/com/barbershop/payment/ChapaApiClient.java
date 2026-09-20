package com.barbershop.payment;

import com.fasterxml.jackson.annotation.JsonProperty;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.web.client.RestTemplateBuilder;
import org.springframework.http.*;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestTemplate;

import java.math.BigDecimal;
import java.util.Map;

@Component
@RequiredArgsConstructor
@Slf4j
public class ChapaApiClient {

    private final RestTemplateBuilder restTemplateBuilder;

    @Value("${chapa.secret-key:CHAPA_SECRET_KEY_MOCK}")
    private String secretKey;

    @Value("${chapa.mock-mode:true}")
    private boolean mockMode;

    @Value("${chapa.callback-url:http://localhost:8080/api/v1/payment/webhook/chapa}")
    private String callbackUrl;

    @Value("${chapa.return-url:http://localhost:3000/booking/confirmed}")
    private String returnUrl;

    public InitializeResponse initialize(String txRef, BigDecimal amountEtb, String customerEmail) {
        if (mockMode) {
            return InitializeResponse.builder()
                    .status("success")
                    .checkoutUrl("https://checkout.chapa.co/checkout/web/payment/" + txRef)
                    .build();
        }

        RestTemplate restTemplate = restTemplateBuilder.build();
        HttpHeaders headers = new HttpHeaders();
        headers.setBearerAuth(secretKey);
        headers.setContentType(MediaType.APPLICATION_JSON);

        Map<String, Object> body = Map.of(
                "amount", amountEtb.toPlainString(),
                "currency", "ETB",
                "email", customerEmail,
                "tx_ref", txRef,
                "callback_url", callbackUrl,
                "return_url", returnUrl
        );

        ResponseEntity<ChapaInitializeApiResponse> response = restTemplate.exchange(
                "https://api.chapa.co/v1/transaction/initialize",
                HttpMethod.POST,
                new HttpEntity<>(body, headers),
                ChapaInitializeApiResponse.class
        );

        if (response.getBody() == null || response.getBody().getData() == null) {
            throw new IllegalStateException("Chapa initialize returned empty response");
        }

        return InitializeResponse.builder()
                .status(response.getBody().getStatus())
                .checkoutUrl(response.getBody().getData().getCheckoutUrl())
                .build();
    }

    @Data
    @lombok.Builder
    public static class InitializeResponse {
        private String status;
        private String checkoutUrl;
    }

    @Data
    private static class ChapaInitializeApiResponse {
        private String status;
        private ChapaData data;
    }

    @Data
    private static class ChapaData {
        @JsonProperty("checkout_url")
        private String checkoutUrl;
    }
}
