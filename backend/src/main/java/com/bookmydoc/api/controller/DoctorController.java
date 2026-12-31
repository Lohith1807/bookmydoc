package com.bookmydoc.api.controller;

import com.bookmydoc.api.dto.DoctorAppointmentStatsResponse;
import com.bookmydoc.api.dto.DoctorAvailabilityResponse;
import com.bookmydoc.api.dto.DoctorDetailResponse;
import com.bookmydoc.api.dto.DoctorSummaryResponse;
import com.bookmydoc.api.service.DoctorService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.constraints.Positive;
import java.time.LocalDate;
import java.util.List;
import org.springframework.data.domain.Page;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/doctors")
@Tag(name = "Doctors", description = "Browse doctors, view schedules, and inspect booking statistics")
public class DoctorController {

    private final DoctorService doctorService;

    public DoctorController(DoctorService doctorService) {
        this.doctorService = doctorService;
    }

    @GetMapping
    @Operation(summary = "List doctors with optional specialty filter, pagination, and sorting")
    public ResponseEntity<List<DoctorSummaryResponse>> listDoctors(
            @RequestParam(required = false) String specialty,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "50") int size,
            @RequestParam(defaultValue = "id") String sortBy,
            @RequestParam(defaultValue = "asc") String sortDir) {
        Page<DoctorSummaryResponse> result = doctorService.listDoctors(specialty, page, size, sortBy, sortDir);
        return ResponseEntity.ok()
                .header("X-Total-Count", String.valueOf(result.getTotalElements()))
                .header("X-Total-Pages", String.valueOf(result.getTotalPages()))
                .header("X-Page", String.valueOf(result.getNumber()))
                .header("X-Size", String.valueOf(result.getSize()))
                .body(result.getContent());
    }

    @GetMapping("/{id}")
    @Operation(summary = "Get full doctor details including upcoming slots")
    public DoctorDetailResponse getDoctor(@PathVariable @Positive Long id) {
        return doctorService.getDoctor(id);
    }

    @GetMapping("/{id}/availability")
    @Operation(summary = "Get free appointment slots for a doctor on a given date (YYYY-MM-DD)")
    public DoctorAvailabilityResponse getAvailability(
            @PathVariable @Positive Long id,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate date) {
        return doctorService.getDoctorAvailability(id, date);
    }

    @GetMapping("/stats")
    @Operation(summary = "Get active appointment counts per doctor, highest first")
    public List<DoctorAppointmentStatsResponse> getDoctorStats() {
        return doctorService.getAppointmentCountsPerDoctor();
    }
}
