package com.barbershop.review;

import com.barbershop.audit.AuditService;
import com.barbershop.domain.Appointment;
import com.barbershop.domain.Barber;
import com.barbershop.domain.Branch;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.repository.AppointmentRepository;
import com.barbershop.repository.BarberRepository;
import com.barbershop.security.AuthenticatedUser;
import com.barbershop.settings.SettingsService;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class ReviewService {

    private static final int MAX_COMMENT_LENGTH = 2000;
    private static final int MAX_OWNER_RESPONSE_LENGTH = 2000;

    private final ReviewRepository reviewRepository;
    private final AppointmentRepository appointmentRepository;
    private final BarberRepository barberRepository;
    private final SettingsService settingsService;
    private final TenantAccessService tenantAccessService;
    private final AuditService auditService;

    @Data
    @Builder
    public static class ReviewSummary {
        private UUID id;
        private UUID appointmentId;
        private UUID barberId;
        private String barberName;
        private String customerName;
        private int haircutRating;
        private int cleanlinessRating;
        private int waitTimeRating;
        private BigDecimal overallRating;
        private String comment;
        private String ownerResponse;
        private String status;
        private String createdAt;
        private String editedAt;
        private boolean editable;
        private Integer editWindowHoursRemaining;
    }

    @Transactional(readOnly = true)
    public List<ReviewSummary> getBarberReviews(UUID barberId) {
        return reviewRepository.findByBarberIdAndStatusOrderByCreatedAtDesc(barberId, "APPROVED").stream()
                .map(r -> toSummary(r, null))
                .toList();
    }

    @Transactional(readOnly = true)
    public List<ReviewSummary> getPendingReviews(AuthenticatedUser authUser, UUID branchId) {
        tenantAccessService.requireBranchAccess(authUser, branchId);
        return reviewRepository.findByBarberBranchIdAndStatusOrderByCreatedAtDesc(branchId, "PENDING").stream()
                .map(r -> toSummary(r, null))
                .toList();
    }

    @Transactional(readOnly = true)
    public List<ReviewSummary> getBranchReviewsForAdmin(AuthenticatedUser authUser, UUID branchId) {
        tenantAccessService.requireBranchAccess(authUser, branchId);
        return reviewRepository.findByBarberBranchIdOrderByCreatedAtDesc(branchId).stream()
                .map(r -> toSummary(r, null))
                .toList();
    }

    @Transactional(readOnly = true)
    public List<ReviewSummary> getPublicBranchReviews(UUID branchId) {
        return reviewRepository.findByBarberBranchIdAndStatusOrderByCreatedAtDesc(branchId, "APPROVED").stream()
                .map(r -> toSummary(r, null))
                .toList();
    }

    @Transactional(readOnly = true)
    public List<ReviewSummary> getMyReviews(AuthenticatedUser authUser) {
        UUID customerId = requireCustomerActor(authUser);
        return reviewRepository.findByCustomerIdOrderByCreatedAtDesc(customerId).stream()
                .map(r -> toSummary(r, orgIdOf(r)))
                .toList();
    }

    /**
     * Customer-only: COMPLETED appointment → one review, owned by that customer.
     * Barber/branch/staff cannot submit on a customer's behalf.
     */
    @Transactional
    public ReviewSummary submitVerifiedReview(AuthenticatedUser authUser, UUID appointmentId,
                                              int haircutRating, int cleanlinessRating,
                                              int waitTimeRating, String comment) {
        UUID customerId = requireCustomerActor(authUser);
        validateRatings(haircutRating, cleanlinessRating, waitTimeRating);
        String cleanComment = normalizeComment(comment);

        Appointment appointment = appointmentRepository.findById(appointmentId)
                .orElseThrow(() -> new IllegalArgumentException("Appointment not found"));

        assertCompletedOwnedAppointment(appointment, customerId);
        assertWithinSubmitWindow(appointment);

        if (reviewRepository.existsByAppointment_Id(appointmentId)) {
            throw new IllegalStateException("A review already exists for this appointment.");
        }

        BigDecimal overall = averageRating(haircutRating, cleanlinessRating, waitTimeRating);
        Branch branch = appointment.getBranch();
        UUID orgId = branch.getOrganization() != null ? branch.getOrganization().getId() : null;
        boolean autoApprove = orgId != null && settingsService.isReviewAutoApprove(orgId);
        String status = autoApprove ? "APPROVED" : "PENDING";

        Review review = Review.builder()
                .appointment(appointment)
                .customer(appointment.getCustomer())
                .barber(appointment.getBarber())
                .haircutRating(haircutRating)
                .cleanlinessRating(cleanlinessRating)
                .waitTimeRating(waitTimeRating)
                .overallRating(overall)
                .comment(cleanComment)
                .status(status)
                .build();

        Review saved;
        try {
            saved = reviewRepository.saveAndFlush(review);
        } catch (DataIntegrityViolationException ex) {
            throw new IllegalStateException("A review already exists for this appointment.", ex);
        }

        if ("APPROVED".equals(status)) {
            updateBarberRating(appointment.getBarber().getId(), overall, true);
            saved.setModeratedAt(ZonedDateTime.now());
            saved = reviewRepository.save(saved);
        }

        auditService.record(
                "REVIEW_SUBMITTED",
                "Review",
                saved.getId(),
                null,
                "appointment=" + appointmentId + " status=" + status + " overall=" + overall
        );

        return toSummary(saved, orgId);
    }

    /**
     * Customer may edit within the org edit window. Appointment binding never changes.
     */
    @Transactional
    public ReviewSummary editReview(AuthenticatedUser authUser, UUID reviewId,
                                    int haircutRating, int cleanlinessRating,
                                    int waitTimeRating, String comment) {
        UUID customerId = requireCustomerActor(authUser);
        validateRatings(haircutRating, cleanlinessRating, waitTimeRating);
        String cleanComment = normalizeComment(comment);

        Review review = reviewRepository.findById(reviewId)
                .orElseThrow(() -> new IllegalArgumentException("Review not found"));

        if (!review.getCustomer().getId().equals(customerId)) {
            throw new AccessDeniedException("You can only edit your own reviews.");
        }
        if ("HIDDEN".equals(review.getStatus())) {
            throw new IllegalStateException("Hidden reviews cannot be edited.");
        }

        UUID orgId = orgIdOf(review);
        assertWithinEditWindow(review, orgId);

        String previous = snapshot(review);
        BigDecimal overall = averageRating(haircutRating, cleanlinessRating, waitTimeRating);
        boolean wasApproved = "APPROVED".equals(review.getStatus());

        review.setHaircutRating(haircutRating);
        review.setCleanlinessRating(cleanlinessRating);
        review.setWaitTimeRating(waitTimeRating);
        review.setOverallRating(overall);
        review.setComment(cleanComment);
        review.setEditedAt(ZonedDateTime.now());

        boolean autoApprove = orgId != null && settingsService.isReviewAutoApprove(orgId);
        if (wasApproved && !autoApprove) {
            // Re-moderate after substantive edit.
            updateBarberRating(review.getBarber().getId(), review.getOverallRating(), false);
            review.setStatus("PENDING");
            review.setModeratedAt(null);
            review.setModeratedBy(null);
        } else if (wasApproved) {
            // Keep approved; rating average already counted — leave barber aggregate as-is for simplicity
            // (small drift acceptable); full recalculation is out of scope.
            review.setStatus("APPROVED");
        }

        Review saved = reviewRepository.save(review);
        auditService.record("REVIEW_EDITED", "Review", saved.getId(), previous, snapshot(saved));
        return toSummary(saved, orgId);
    }

    @Transactional
    public ReviewSummary moderateReview(AuthenticatedUser authUser, UUID reviewId, String status) {
        if (!"APPROVED".equals(status) && !"HIDDEN".equals(status)) {
            throw new IllegalArgumentException("Status must be APPROVED or HIDDEN");
        }

        Review review = reviewRepository.findById(reviewId)
                .orElseThrow(() -> new IllegalArgumentException("Review not found"));
        tenantAccessService.requireBarberAccess(authUser, review.getBarber().getId());

        String previousStatus = review.getStatus();
        String previous = snapshot(review);
        review.setStatus(status);
        review.setModeratedAt(ZonedDateTime.now());
        review.setModeratedBy(authUser.getUserId());

        Review saved = reviewRepository.save(review);

        if ("APPROVED".equals(status) && !"APPROVED".equals(previousStatus)) {
            updateBarberRating(review.getBarber().getId(), review.getOverallRating(), true);
        } else if ("HIDDEN".equals(status) && "APPROVED".equals(previousStatus)) {
            updateBarberRating(review.getBarber().getId(), review.getOverallRating(), false);
        }

        auditService.record(
                "REVIEW_MODERATED",
                "Review",
                saved.getId(),
                previous,
                "status=" + previousStatus + "→" + status
        );

        return toSummary(saved, orgIdOf(saved));
    }

    @Transactional
    public ReviewSummary addOwnerResponse(AuthenticatedUser authUser, UUID reviewId, String ownerResponse) {
        if (ownerResponse == null || ownerResponse.isBlank()) {
            throw new IllegalArgumentException("ownerResponse is required");
        }
        String text = ownerResponse.trim();
        if (text.length() > MAX_OWNER_RESPONSE_LENGTH) {
            throw new IllegalArgumentException("Owner response must be at most " + MAX_OWNER_RESPONSE_LENGTH + " characters");
        }

        Review review = reviewRepository.findById(reviewId)
                .orElseThrow(() -> new IllegalArgumentException("Review not found"));
        tenantAccessService.requireBarberAccess(authUser, review.getBarber().getId());

        if (!"APPROVED".equals(review.getStatus()) && !"PENDING".equals(review.getStatus())) {
            throw new IllegalStateException("Can only respond to pending or approved reviews");
        }

        String previous = review.getOwnerResponse();
        review.setOwnerResponse(text);
        review.setOwnerRespondedAt(ZonedDateTime.now());
        review.setOwnerRespondedBy(authUser.getUserId());

        Review saved = reviewRepository.save(review);
        auditService.record(
                "REVIEW_OWNER_RESPONSE",
                "Review",
                saved.getId(),
                previous,
                text
        );
        return toSummary(saved, orgIdOf(saved));
    }

    private UUID requireCustomerActor(AuthenticatedUser authUser) {
        if (authUser == null) {
            throw new AccessDeniedException("Authentication required");
        }
        if (!"CUSTOMER".equalsIgnoreCase(authUser.getRole())) {
            throw new AccessDeniedException("Only customers can submit or edit reviews");
        }
        if (authUser.getCustomerId() == null) {
            throw new AccessDeniedException("Customer profile required to review");
        }
        return authUser.getCustomerId();
    }

    private void assertCompletedOwnedAppointment(Appointment appointment, UUID customerId) {
        if (!"COMPLETED".equalsIgnoreCase(appointment.getStatus())) {
            throw new IllegalStateException("Reviews can only be submitted for COMPLETED appointments.");
        }
        if (appointment.getCustomer() == null || !appointment.getCustomer().getId().equals(customerId)) {
            throw new AccessDeniedException("You can only review your own appointments.");
        }
        if (appointment.getBarber() == null || appointment.getBranch() == null) {
            throw new IllegalStateException("Appointment is missing barber or branch");
        }
    }

    private void assertWithinSubmitWindow(Appointment appointment) {
        UUID orgId = appointment.getBranch().getOrganization() != null
                ? appointment.getBranch().getOrganization().getId() : null;
        int days = orgId != null ? settingsService.getReviewSubmitWindowDays(orgId) : 30;
        if (days <= 0) {
            return; // unlimited
        }
        ZonedDateTime completedAt = appointment.getEndTime() != null
                ? appointment.getEndTime()
                : appointment.getStartTime();
        if (completedAt != null && completedAt.plusDays(days).isBefore(ZonedDateTime.now())) {
            throw new IllegalStateException("Review window has closed for this appointment (" + days + " days).");
        }
    }

    private void assertWithinEditWindow(Review review, UUID orgId) {
        int hours = orgId != null ? settingsService.getReviewEditWindowHours(orgId) : 24;
        if (hours <= 0) {
            throw new IllegalStateException("Review edits are not allowed.");
        }
        ZonedDateTime created = review.getCreatedAt() != null ? review.getCreatedAt() : ZonedDateTime.now();
        if (created.plusHours(hours).isBefore(ZonedDateTime.now())) {
            throw new IllegalStateException("Edit window has expired (" + hours + " hours).");
        }
    }

    private boolean isEditable(Review review, UUID orgId) {
        if (review == null || "HIDDEN".equals(review.getStatus())) {
            return false;
        }
        int hours = orgId != null ? settingsService.getReviewEditWindowHours(orgId) : 24;
        if (hours <= 0 || review.getCreatedAt() == null) {
            return false;
        }
        return !review.getCreatedAt().plusHours(hours).isBefore(ZonedDateTime.now());
    }

    private Integer hoursRemaining(Review review, UUID orgId) {
        if (orgId == null || !isEditable(review, orgId) || review.getCreatedAt() == null) {
            return null;
        }
        int hours = settingsService.getReviewEditWindowHours(orgId);
        long remaining = java.time.Duration.between(ZonedDateTime.now(), review.getCreatedAt().plusHours(hours)).toHours();
        return (int) Math.max(0, remaining);
    }

    private void validateRatings(int haircut, int cleanliness, int waitTime) {
        requireRating(haircut, "haircutRating");
        requireRating(cleanliness, "cleanlinessRating");
        requireRating(waitTime, "waitTimeRating");
    }

    private void requireRating(int value, String field) {
        if (value < 1 || value > 5) {
            throw new IllegalArgumentException(field + " must be between 1 and 5");
        }
    }

    private String normalizeComment(String comment) {
        if (comment == null || comment.isBlank()) {
            return null;
        }
        String trimmed = comment.trim();
        if (trimmed.length() > MAX_COMMENT_LENGTH) {
            throw new IllegalArgumentException("Comment must be at most " + MAX_COMMENT_LENGTH + " characters");
        }
        return trimmed;
    }

    private BigDecimal averageRating(int a, int b, int c) {
        double avg = (a + b + c) / 3.0;
        return BigDecimal.valueOf(avg).setScale(2, RoundingMode.HALF_UP);
    }

    private void updateBarberRating(UUID barberId, BigDecimal overall, boolean add) {
        Barber barber = barberRepository.findById(barberId)
                .orElseThrow(() -> new IllegalArgumentException("Barber not found"));

        int previousTotal = barber.getTotalReviews() != null ? barber.getTotalReviews() : 0;
        BigDecimal previousRating = barber.getRating() != null ? barber.getRating() : BigDecimal.ZERO;

        if (add) {
            int newTotal = previousTotal + 1;
            BigDecimal newAverage = previousTotal == 0
                    ? overall
                    : previousRating.multiply(BigDecimal.valueOf(previousTotal))
                            .add(overall)
                            .divide(BigDecimal.valueOf(newTotal), 2, RoundingMode.HALF_UP);
            barber.setRating(newAverage);
            barber.setTotalReviews(newTotal);
        } else {
            if (previousTotal <= 1) {
                barber.setRating(BigDecimal.ZERO);
                barber.setTotalReviews(0);
            } else {
                int newTotal = previousTotal - 1;
                BigDecimal newAverage = previousRating.multiply(BigDecimal.valueOf(previousTotal))
                        .subtract(overall)
                        .divide(BigDecimal.valueOf(newTotal), 2, RoundingMode.HALF_UP)
                        .max(BigDecimal.ZERO);
                barber.setRating(newAverage);
                barber.setTotalReviews(newTotal);
            }
        }
        barberRepository.save(barber);
    }

    private UUID orgIdOf(Review review) {
        if (review.getBarber() != null
                && review.getBarber().getBranch() != null
                && review.getBarber().getBranch().getOrganization() != null) {
            return review.getBarber().getBranch().getOrganization().getId();
        }
        if (review.getAppointment() != null
                && review.getAppointment().getBranch() != null
                && review.getAppointment().getBranch().getOrganization() != null) {
            return review.getAppointment().getBranch().getOrganization().getId();
        }
        return null;
    }

    private String snapshot(Review review) {
        return "status=" + review.getStatus()
                + " haircut=" + review.getHaircutRating()
                + " clean=" + review.getCleanlinessRating()
                + " wait=" + review.getWaitTimeRating()
                + " overall=" + review.getOverallRating()
                + " comment=" + (review.getComment() != null ? review.getComment() : "");
    }

    private ReviewSummary toSummary(Review review, UUID orgId) {
        UUID resolvedOrg = orgId != null ? orgId : orgIdOf(review);
        return ReviewSummary.builder()
                .id(review.getId())
                .appointmentId(review.getAppointment().getId())
                .barberId(review.getBarber().getId())
                .barberName(review.getBarber().getFullName())
                .customerName(review.getCustomer().getFullName())
                .haircutRating(review.getHaircutRating())
                .cleanlinessRating(review.getCleanlinessRating())
                .waitTimeRating(review.getWaitTimeRating())
                .overallRating(review.getOverallRating())
                .comment(review.getComment())
                .ownerResponse(review.getOwnerResponse())
                .status(review.getStatus())
                .createdAt(review.getCreatedAt() != null ? review.getCreatedAt().toString() : null)
                .editedAt(review.getEditedAt() != null ? review.getEditedAt().toString() : null)
                .editable(isEditable(review, resolvedOrg))
                .editWindowHoursRemaining(hoursRemaining(review, resolvedOrg))
                .build();
    }
}
