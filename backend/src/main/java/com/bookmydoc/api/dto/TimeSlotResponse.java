package com.bookmydoc.api.dto;

import java.time.LocalDateTime;

public record TimeSlotResponse(
        String date,
        String time,
        LocalDateTime appointmentTime,
        boolean booked) {}
