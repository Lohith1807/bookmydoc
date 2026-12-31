package com.bookmydoc.api.dto;

import java.time.LocalDate;
import java.util.List;

public record DoctorAvailabilityResponse(
        Long doctorId,
        LocalDate date,
        List<TimeSlotResponse> slots) {}
