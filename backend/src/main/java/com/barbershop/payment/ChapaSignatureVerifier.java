package com.barbershop.payment;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.nio.charset.StandardCharsets;
import java.util.HexFormat;

@Component
public class ChapaSignatureVerifier {

    private final String chapaSecretKey;
    private final boolean mockMode;

    public ChapaSignatureVerifier(
            @Value("${chapa.secret-key:CHAPA_SECRET_KEY_MOCK}") String chapaSecretKey,
            @Value("${chapa.mock-mode:true}") boolean mockMode) {
        this.chapaSecretKey = chapaSecretKey;
        this.mockMode = mockMode;
    }

    public boolean verify(String txRef, String status, String signature) {
        if (signature == null || signature.isBlank()) {
            return mockMode;
        }

        String expected = computeSignature(txRef, status);
        return constantTimeEquals(expected, signature);
    }

    public String computeSignature(String txRef, String status) {
        String payload = txRef + "|" + status;
        try {
            Mac mac = Mac.getInstance("HmacSHA256");
            mac.init(new SecretKeySpec(chapaSecretKey.getBytes(StandardCharsets.UTF_8), "HmacSHA256"));
            byte[] hash = mac.doFinal(payload.getBytes(StandardCharsets.UTF_8));
            return HexFormat.of().formatHex(hash);
        } catch (Exception ex) {
            throw new IllegalStateException("Unable to compute Chapa signature", ex);
        }
    }

    private boolean constantTimeEquals(String a, String b) {
        if (a == null || b == null) {
            return false;
        }
        byte[] aBytes = a.getBytes(StandardCharsets.UTF_8);
        byte[] bBytes = b.getBytes(StandardCharsets.UTF_8);
        if (aBytes.length != bBytes.length) {
            return false;
        }
        int result = 0;
        for (int i = 0; i < aBytes.length; i++) {
            result |= aBytes[i] ^ bBytes[i];
        }
        return result == 0;
    }
}
