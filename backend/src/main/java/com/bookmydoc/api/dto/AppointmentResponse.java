package com.bookmydoc.api.dto;

import com.bookmydoc.api.model.AppointmentStatus;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDateTime;

public record AppointmentResponse(
        Long id,
        Long doctorId,
        String doctorName,
        String doctorSpecialty,
        BigDecimal fee,
        Long patientId,
        String patientName,
        String patientPhone,
        LocalDateTime appointmentTime,
        AppointmentStatus status,
        String reason,
        Instant createdAt) {}
