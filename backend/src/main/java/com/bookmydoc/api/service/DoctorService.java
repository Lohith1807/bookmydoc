package com.bookmydoc.api.service;

import com.bookmydoc.api.dto.DoctorAppointmentStatsResponse;
import com.bookmydoc.api.dto.DoctorAvailabilityResponse;
import com.bookmydoc.api.dto.DoctorDetailResponse;
import com.bookmydoc.api.dto.DoctorSummaryResponse;
import com.bookmydoc.api.dto.TimeSlotResponse;
import com.bookmydoc.api.exception.BadRequestException;
import com.bookmydoc.api.exception.ResourceNotFoundException;
import com.bookmydoc.api.model.Doctor;
import com.bookmydoc.api.repository.DoctorRepository;
import java.time.Clock;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class DoctorService {

    private static final int MAX_PAGE_SIZE = 100;
    private static final Map<String, String> ALLOWED_SORT_FIELDS = Map.of(
            "id", "id",
            "name", "name",
            "specialty", "specialty",
            "fee", "consultationFee",
            "consultationFee", "consultationFee",
            "experienceYears", "experienceYears");

    private final DoctorRepository doctorRepository;
    private final SlotAvailabilityService slotAvailabilityService;
    private final Clock clock;

    public DoctorService(
            DoctorRepository doctorRepository,
            SlotAvailabilityService slotAvailabilityService,
            Clock clock) {
        this.doctorRepository = doctorRepository;
        this.slotAvailabilityService = slotAvailabilityService;
        this.clock = clock;
    }

    @Transactional(readOnly = true)
    public Page<DoctorSummaryResponse> listDoctors(
            String specialty,
            int page,
            int size,
            String sortBy,
            String sortDir) {
        if (page < 0) {
            throw new BadRequestException("page must be >= 0");
        }
        int clampedSize = Math.min(Math.max(size, 1), MAX_PAGE_SIZE);
        String sortField = ALLOWED_SORT_FIELDS.get(sortBy == null ? "id" : sortBy.trim());
        if (sortField == null) {
            throw new BadRequestException("Unsupported sortBy field");
        }

        Sort.Direction direction = "desc".equalsIgnoreCase(sortDir)
                ? Sort.Direction.DESC
                : Sort.Direction.ASC;
        Sort sort = Sort.by(direction, sortField).and(Sort.by(Sort.Direction.ASC, "id"));
        Pageable pageable = PageRequest.of(page, clampedSize, sort);

        Page<Doctor> doctors = (specialty == null || specialty.isBlank())
                ? doctorRepository.findAll(pageable)
                : doctorRepository.findBySpecialtyIgnoreCase(specialty.trim(), pageable);

        return doctors.map(this::toSummary);
    }

    @Transactional(readOnly = true)
    public DoctorDetailResponse getDoctor(Long id) {
        Doctor doctor = findDoctorOrThrow(id);
        List<TimeSlotResponse> slots = slotAvailabilityService.buildUpcomingSlots(doctor);
        return new DoctorDetailResponse(
                doctor.getId(),
                doctor.getName(),
                doctor.getSpecialty(),
                doctor.getConsultationFee(),
                doctor.getExperienceYears(),
                doctor.isAcceptsBookings(),
                slots);
    }

    @Transactional(readOnly = true)
    public DoctorAvailabilityResponse getDoctorAvailability(Long id, LocalDate date) {
        if (date.isBefore(LocalDate.now(clock))) {
            throw new BadRequestException("Availability date must not be in the past");
        }
        Doctor doctor = findDoctorOrThrow(id);
        List<TimeSlotResponse> freeSlots = slotAvailabilityService.findFreeSlotsForDate(doctor, date);
        return new DoctorAvailabilityResponse(doctor.getId(), date, freeSlots);
    }

    @Transactional(readOnly = true)
    public List<DoctorAppointmentStatsResponse> getAppointmentCountsPerDoctor() {
        return doctorRepository.findAppointmentCountsByDoctor();
    }

    private Doctor findDoctorOrThrow(Long id) {
        return doctorRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("Doctor not found with id: " + id));
    }

    private DoctorSummaryResponse toSummary(Doctor doctor) {
        return new DoctorSummaryResponse(
                doctor.getId(),
                doctor.getName(),
                doctor.getSpecialty(),
                doctor.getConsultationFee(),
                doctor.getExperienceYears(),
                doctor.isAcceptsBookings());
    }
}
