package com.barbershop.payment;

import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

class ChapaSignatureVerifierTest {

    @Test
    void verify_acceptsMissingSignatureInMockMode() {
        ChapaSignatureVerifier verifier = new ChapaSignatureVerifier("CHAPA_SECRET_KEY_MOCK", true);
        assertTrue(verifier.verify("tx-123", "success", null));
    }

    @Test
    void verify_rejectsMissingSignatureInProductionMode() {
        ChapaSignatureVerifier verifier = new ChapaSignatureVerifier("production-secret-key-32-chars!", false);
        assertFalse(verifier.verify("tx-123", "success", null));
    }

    @Test
    void verify_rejectsInvalidSignatureWhenProvided() {
        ChapaSignatureVerifier verifier = new ChapaSignatureVerifier("CHAPA_SECRET_KEY_MOCK", true);
        assertFalse(verifier.verify("tx-123", "success", "invalid-signature"));
    }

    @Test
    void verify_acceptsValidComputedSignature() {
        ChapaSignatureVerifier verifier = new ChapaSignatureVerifier("test-secret-key-32-characters-long!", false);
        String signature = verifier.computeSignature("tx-123", "success");
        assertTrue(verifier.verify("tx-123", "success", signature));
    }
}
