package com.bookmydoc.api.dto;

import java.math.BigDecimal;

public record DoctorSummaryResponse(
        Long id,
        String name,
        String specialty,
        BigDecimal fee,
        int experienceYears,
        boolean acceptsBookings) {}
