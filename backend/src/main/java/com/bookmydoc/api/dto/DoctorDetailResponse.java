package com.bookmydoc.api.dto;

import java.math.BigDecimal;
import java.util.List;

public record DoctorDetailResponse(
        Long id,
        String name,
        String specialty,
        BigDecimal fee,
        int experienceYears,
        boolean acceptsBookings,
        List<TimeSlotResponse> slots) {}
