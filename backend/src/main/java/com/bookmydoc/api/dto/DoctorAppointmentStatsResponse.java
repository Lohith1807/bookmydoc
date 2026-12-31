package com.bookmydoc.api.dto;

public record DoctorAppointmentStatsResponse(
        Long doctorId,
        String doctorName,
        String specialty,
        long bookedAppointments) {}
