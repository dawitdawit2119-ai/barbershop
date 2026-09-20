package com.barbershop.review;

import com.barbershop.erp.ErpPermissionService;
import com.barbershop.organization.SecurityUtils;
import com.barbershop.security.AuthenticatedUser;
import com.barbershop.service.AppointmentService;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/reviews")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class ReviewController {

    private final ReviewService reviewService;
    private final AppointmentService appointmentService;
    private final ErpPermissionService erpPermissionService;

    @Data
    public static class SubmitReviewRequest {
        private UUID appointmentId;
        private int haircutRating;
        private int cleanlinessRating;
        private int waitTimeRating;
        private String comment;
    }

    @Data
    public static class EditReviewRequest {
        private int haircutRating;
        private int cleanlinessRating;
        private int waitTimeRating;
        private String comment;
    }

    /** Customer only — COMPLETED appointment they own. */
    @PostMapping("/submit")
    public ResponseEntity<ReviewService.ReviewSummary> submitReview(
            @RequestBody SubmitReviewRequest request) {
        AuthenticatedUser auth = SecurityUtils.requireAuthenticated();
        return ResponseEntity.ok(reviewService.submitVerifiedReview(
                auth,
                request.getAppointmentId(),
                request.getHaircutRating(),
                request.getCleanlinessRating(),
                request.getWaitTimeRating(),
                request.getComment()));
    }

    /** Customer edit within org edit window; appointment binding never changes. */
    @PatchMapping("/{reviewId}")
    public ResponseEntity<ReviewService.ReviewSummary> editReview(
            @PathVariable UUID reviewId,
            @RequestBody EditReviewRequest request) {
        AuthenticatedUser auth = SecurityUtils.requireAuthenticated();
        return ResponseEntity.ok(reviewService.editReview(
                auth,
                reviewId,
                request.getHaircutRating(),
                request.getCleanlinessRating(),
                request.getWaitTimeRating(),
                request.getComment()));
    }

    @GetMapping("/mine")
    public ResponseEntity<List<ReviewService.ReviewSummary>> myReviews() {
        AuthenticatedUser auth = SecurityUtils.requireAuthenticated();
        return ResponseEntity.ok(reviewService.getMyReviews(auth));
    }

    @GetMapping("/barber/{barberId}")
    public ResponseEntity<List<ReviewService.ReviewSummary>> getBarberReviews(@PathVariable UUID barberId) {
        return ResponseEntity.ok(reviewService.getBarberReviews(barberId));
    }

    @GetMapping("/branch/{branchId}/public")
    public ResponseEntity<List<ReviewService.ReviewSummary>> getPublicBranchReviews(@PathVariable UUID branchId) {
        return ResponseEntity.ok(reviewService.getPublicBranchReviews(branchId));
    }

    @GetMapping("/branch/{branchId}")
    public ResponseEntity<List<ReviewService.ReviewSummary>> getBranchReviews(@PathVariable UUID branchId) {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        erpPermissionService.requirePermission(user, "reviews.view");
        return ResponseEntity.ok(reviewService.getBranchReviewsForAdmin(user, branchId));
    }

    @GetMapping("/branch/{branchId}/pending")
    public ResponseEntity<List<ReviewService.ReviewSummary>> getPendingReviews(@PathVariable UUID branchId) {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        erpPermissionService.requirePermission(user, "reviews.moderate");
        return ResponseEntity.ok(reviewService.getPendingReviews(user, branchId));
    }

    @GetMapping("/reviewable")
    public ResponseEntity<List<AppointmentService.AppointmentSummary>> getReviewableAppointments() {
        AuthenticatedUser auth = SecurityUtils.requireAuthenticated();
        if (auth.getCustomerId() == null || !"CUSTOMER".equalsIgnoreCase(auth.getRole())) {
            return ResponseEntity.status(403).build();
        }
        return ResponseEntity.ok(appointmentService.getReviewableAppointments(auth.getCustomerId()));
    }

    @Data
    public static class OwnerResponseRequest {
        private String ownerResponse;
    }

    @PatchMapping("/{reviewId}/respond")
    public ResponseEntity<ReviewService.ReviewSummary> respond(
            @PathVariable UUID reviewId,
            @RequestBody OwnerResponseRequest request) {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        erpPermissionService.requirePermission(user, "reviews.respond");
        return ResponseEntity.ok(reviewService.addOwnerResponse(user, reviewId, request.getOwnerResponse()));
    }

    @Data
    public static class ModerateReviewRequest {
        private String status;
    }

    @PatchMapping("/{reviewId}/moderate")
    public ResponseEntity<ReviewService.ReviewSummary> moderate(
            @PathVariable UUID reviewId,
            @RequestBody ModerateReviewRequest request) {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        erpPermissionService.requirePermission(user, "reviews.moderate");
        return ResponseEntity.ok(reviewService.moderateReview(user, reviewId, request.getStatus()));
    }
}
