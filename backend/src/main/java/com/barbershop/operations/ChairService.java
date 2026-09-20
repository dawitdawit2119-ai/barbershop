package com.barbershop.operations;

import com.barbershop.domain.*;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.repository.*;
import com.barbershop.security.AuthenticatedUser;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalTime;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class ChairService {

    private final ChairRepository chairRepository;
    private final ChairAssignmentRepository assignmentRepository;
    private final ShiftTemplateRepository shiftTemplateRepository;
    private final BarberRepository barberRepository;
    private final BranchRepository branchRepository;
    private final WalkinQueueRepository walkinQueueRepository;
    private final TenantAccessService tenantAccessService;
    private final BarberScheduleRepository barberScheduleRepository;

    @Data
    @Builder
    public static class ChairDto {
        private UUID id;
        private UUID branchId;
        private String label;
        private int sortOrder;
        private boolean active;
        private String status;
        private UUID assignedBarberId;
        private String assignedBarberName;
        private String currentCustomerName;
    }

    @Data
    @Builder
    public static class ShiftTemplateDto {
        private UUID id;
        private UUID branchId;
        private String name;
        private LocalTime startTime;
        private LocalTime endTime;
        private int daysMask;
        private boolean active;
    }

    @Data
    @Builder
    public static class UtilizationReport {
        private UUID branchId;
        private int totalChairs;
        private int activeChairs;
        private int occupiedChairs;
        private double utilizationPercent;
        private List<ChairDto> chairs;
    }

    @Data
    public static class AssignRequest {
        private UUID barberId;
    }

    @Data
    public static class ShiftTemplateRequest {
        private String name;
        private LocalTime startTime;
        private LocalTime endTime;
        private Integer daysMask;
        private Boolean active;
    }

    @Transactional(readOnly = true)
    public List<ChairDto> listChairs(AuthenticatedUser user, UUID branchId) {
        tenantAccessService.requireBranchAccess(user, branchId);
        return toChairDtos(branchId);
    }

    @Transactional(readOnly = true)
    public UtilizationReport utilization(AuthenticatedUser user, UUID branchId) {
        tenantAccessService.requireBranchAccess(user, branchId);
        return utilizationInternal(branchId);
    }

    @Transactional(readOnly = true)
    public UtilizationReport utilizationInternal(UUID branchId) {
        List<ChairDto> chairs = toChairDtos(branchId);
        int total = chairs.size();
        int active = (int) chairs.stream().filter(ChairDto::isActive).count();
        int occupied = (int) chairs.stream().filter(c -> "OCCUPIED".equals(c.getStatus()) || "CUTTING".equals(c.getStatus())).count();
        double pct = active == 0 ? 0 : (occupied * 100.0) / active;
        return UtilizationReport.builder()
                .branchId(branchId)
                .totalChairs(total)
                .activeChairs(active)
                .occupiedChairs(occupied)
                .utilizationPercent(Math.round(pct * 10) / 10.0)
                .chairs(chairs)
                .build();
    }

    @Transactional
    public ChairDto assign(AuthenticatedUser user, UUID chairId, AssignRequest request) {
        Chair chair = chairRepository.findById(chairId)
                .orElseThrow(() -> new IllegalArgumentException("Chair not found"));
        tenantAccessService.requireBranchAccess(user, chair.getBranch().getId());
        Barber barber = barberRepository.findById(request.getBarberId())
                .orElseThrow(() -> new IllegalArgumentException("Barber not found"));
        if (!barber.getBranch().getId().equals(chair.getBranch().getId())) {
            throw new IllegalArgumentException("Barber must belong to the same branch");
        }

        assignmentRepository.findFirstByChairIdAndEndsAtIsNullOrderByStartsAtDesc(chairId)
                .ifPresent(a -> {
                    a.setEndsAt(ZonedDateTime.now());
                    assignmentRepository.save(a);
                });

        assignmentRepository.save(ChairAssignment.builder()
                .chair(chair)
                .barber(barber)
                .startsAt(ZonedDateTime.now())
                .build());
        chair.setStatus("ASSIGNED");
        chairRepository.save(chair);
        return toChairDtos(chair.getBranch().getId()).stream()
                .filter(c -> c.getId().equals(chairId))
                .findFirst()
                .orElseThrow();
    }

    @Transactional
    public ChairDto unassign(AuthenticatedUser user, UUID chairId) {
        Chair chair = chairRepository.findById(chairId)
                .orElseThrow(() -> new IllegalArgumentException("Chair not found"));
        tenantAccessService.requireBranchAccess(user, chair.getBranch().getId());
        assignmentRepository.findFirstByChairIdAndEndsAtIsNullOrderByStartsAtDesc(chairId)
                .ifPresent(a -> {
                    a.setEndsAt(ZonedDateTime.now());
                    assignmentRepository.save(a);
                });
        chair.setStatus("AVAILABLE");
        chairRepository.save(chair);
        return toChairDtos(chair.getBranch().getId()).stream()
                .filter(c -> c.getId().equals(chairId))
                .findFirst()
                .orElseThrow();
    }

    @Transactional(readOnly = true)
    public List<ShiftTemplateDto> listTemplates(AuthenticatedUser user, UUID branchId) {
        tenantAccessService.requireBranchAccess(user, branchId);
        return shiftTemplateRepository.findByBranchIdOrderByStartTimeAsc(branchId).stream()
                .map(this::toTemplateDto)
                .toList();
    }

    @Transactional
    public ShiftTemplateDto createTemplate(AuthenticatedUser user, UUID branchId, ShiftTemplateRequest request) {
        tenantAccessService.requireBranchAccess(user, branchId);
        Branch branch = branchRepository.findById(branchId)
                .orElseThrow(() -> new IllegalArgumentException("Branch not found"));
        ShiftTemplate template = ShiftTemplate.builder()
                .branch(branch)
                .name(require(request.getName(), "name"))
                .startTime(request.getStartTime() != null ? request.getStartTime() : LocalTime.of(8, 0))
                .endTime(request.getEndTime() != null ? request.getEndTime() : LocalTime.of(20, 0))
                .daysMask(request.getDaysMask() != null ? request.getDaysMask() : 62)
                .isActive(request.getActive() == null || request.getActive())
                .build();
        return toTemplateDto(shiftTemplateRepository.save(template));
    }

    @Transactional
    public int applyTemplateToBarber(AuthenticatedUser user, UUID templateId, UUID barberId) {
        ShiftTemplate template = shiftTemplateRepository.findById(templateId)
                .orElseThrow(() -> new IllegalArgumentException("Shift template not found"));
        tenantAccessService.requireBranchAccess(user, template.getBranch().getId());
        Barber barber = barberRepository.findById(barberId)
                .orElseThrow(() -> new IllegalArgumentException("Barber not found"));
        if (!barber.getBranch().getId().equals(template.getBranch().getId())) {
            throw new IllegalArgumentException("Barber must belong to template branch");
        }

        int applied = 0;
        for (int dow = 1; dow <= 7; dow++) {
            final int dayOfWeek = dow;
            int bit = 1 << (dayOfWeek - 1);
            if ((template.getDaysMask() & bit) == 0) {
                continue;
            }
            BarberSchedule schedule = barberScheduleRepository.findByBarberIdAndDayOfWeek(barberId, dayOfWeek)
                    .orElseGet(() -> BarberSchedule.builder().barber(barber).dayOfWeek(dayOfWeek).build());
            schedule.setStartTime(template.getStartTime());
            schedule.setEndTime(template.getEndTime());
            schedule.setIsActive(true);
            barberScheduleRepository.save(schedule);
            applied++;
        }
        return applied;
    }

    private List<ChairDto> toChairDtos(UUID branchId) {
        Map<UUID, ChairAssignment> active = assignmentRepository.findActiveByBranch(branchId).stream()
                .collect(Collectors.toMap(a -> a.getChair().getId(), a -> a, (a, b) -> a));
        List<WalkinQueue> inChair = walkinQueueRepository.findByBranchIdAndStatusInOrderByQueueNumberAsc(
                branchId, List.of("IN_CHAIR"));

        return chairRepository.findByBranchIdOrderBySortOrderAsc(branchId).stream().map(chair -> {
            ChairAssignment assignment = active.get(chair.getId());
            UUID barberId = assignment != null ? assignment.getBarber().getId() : null;
            String barberName = assignment != null ? assignment.getBarber().getFullName() : null;
            WalkinQueue cutting = barberId == null ? null : inChair.stream()
                    .filter(q -> q.getBarber() != null && q.getBarber().getId().equals(barberId))
                    .findFirst().orElse(null);
            String status = cutting != null ? "OCCUPIED" : (assignment != null ? "ASSIGNED" : chair.getStatus());
            return ChairDto.builder()
                    .id(chair.getId())
                    .branchId(branchId)
                    .label(chair.getLabel())
                    .sortOrder(chair.getSortOrder() != null ? chair.getSortOrder() : 0)
                    .active(Boolean.TRUE.equals(chair.getIsActive()))
                    .status(status)
                    .assignedBarberId(barberId)
                    .assignedBarberName(barberName)
                    .currentCustomerName(cutting != null ? cutting.getCustomerName() : null)
                    .build();
        }).toList();
    }

    private ShiftTemplateDto toTemplateDto(ShiftTemplate t) {
        return ShiftTemplateDto.builder()
                .id(t.getId())
                .branchId(t.getBranch().getId())
                .name(t.getName())
                .startTime(t.getStartTime())
                .endTime(t.getEndTime())
                .daysMask(t.getDaysMask())
                .active(Boolean.TRUE.equals(t.getIsActive()))
                .build();
    }

    private String require(String value, String field) {
        if (value == null || value.isBlank()) throw new IllegalArgumentException(field + " is required");
        return value.trim();
    }
}
