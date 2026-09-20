package com.barbershop.review;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.UUID;

@Repository
public interface ReviewRepository extends JpaRepository<Review, UUID> {
    List<Review> findByBarberIdAndStatusOrderByCreatedAtDesc(UUID barberId, String status);

    List<Review> findByCustomerIdOrderByCreatedAtDesc(UUID customerId);

    boolean existsByAppointment_Id(UUID appointmentId);

    @Query("SELECT r FROM Review r WHERE r.barber.branch.id = :branchId AND r.status = :status ORDER BY r.createdAt DESC")
    List<Review> findByBarberBranchIdAndStatusOrderByCreatedAtDesc(@Param("branchId") UUID branchId,
                                                                   @Param("status") String status);

    @Query("SELECT r FROM Review r WHERE r.barber.branch.id = :branchId ORDER BY r.createdAt DESC")
    List<Review> findByBarberBranchIdOrderByCreatedAtDesc(@Param("branchId") UUID branchId);

    @Query("SELECT COALESCE(AVG(r.overallRating), 0) FROM Review r "
            + "WHERE r.barber.branch.id = :branchId AND r.status = 'APPROVED'")
    Double averageApprovedRatingByBranchId(@Param("branchId") UUID branchId);
}
