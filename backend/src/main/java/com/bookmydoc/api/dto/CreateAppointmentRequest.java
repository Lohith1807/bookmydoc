package com.bookmydoc.api.dto;

import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.time.LocalDateTime;

public record CreateAppointmentRequest(
        @NotNull(message = "doctorId is required")
        Long doctorId,
        Long patientId,
        @Size(max = 120, message = "patientName must be at most 120 characters")
        String patientName,
        @Pattern(regexp = "^\\d{10}$", message = "patientPhone must be exactly 10 digits")
        String patientPhone,
        @NotNull(message = "appointmentTime is required")
        LocalDateTime appointmentTime,
        @Size(max = 500, message = "reason must be at most 500 characters")
        String reason) {}
