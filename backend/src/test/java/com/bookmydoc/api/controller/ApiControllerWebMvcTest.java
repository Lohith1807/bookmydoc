package com.bookmydoc.api.controller;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.bookmydoc.api.config.ClockConfig;
import com.bookmydoc.api.config.SecurityConfig;
import com.bookmydoc.api.dto.AppointmentResponse;
import com.bookmydoc.api.dto.DoctorAppointmentStatsResponse;
import com.bookmydoc.api.dto.DoctorAvailabilityResponse;
import com.bookmydoc.api.dto.DoctorSummaryResponse;
import com.bookmydoc.api.dto.TimeSlotResponse;
import com.bookmydoc.api.exception.BadRequestException;
import com.bookmydoc.api.exception.ResourceNotFoundException;
import com.bookmydoc.api.exception.SlotConflictException;
import com.bookmydoc.api.model.AppointmentStatus;
import com.bookmydoc.api.service.AppointmentService;
import com.bookmydoc.api.service.DoctorService;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.data.domain.PageImpl;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

@WebMvcTest({DoctorController.class, AppointmentController.class})
@Import({SecurityConfig.class, ClockConfig.class})
class ApiControllerWebMvcTest {

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private DoctorService doctorService;

    @MockitoBean
    private AppointmentService appointmentService;

    @Test
    @DisplayName("GET /doctors returns list with pagination headers and security headers")
    void shouldListDoctorsWithHeaders() throws Exception {
        var doctor = new DoctorSummaryResponse(1L, "Dr. Ananya Reddy", "Cardiology", new BigDecimal("800.00"), 12, true);
        when(doctorService.listDoctors(null, 0, 50, "id", "asc"))
                .thenReturn(new PageImpl<>(List.of(doctor)));

        mockMvc.perform(get("/doctors"))
                .andExpect(status().isOk())
                .andExpect(header().string("X-Total-Count", "1"))
                .andExpect(header().string("X-Content-Type-Options", "nosniff"))
                .andExpect(header().string("X-Frame-Options", "DENY"))
                .andExpect(jsonPath("$[0].name").value("Dr. Ananya Reddy"));
    }

    @Test
    @DisplayName("GET /doctors/{id} returns 404 JSON error when doctor is missing")
    void shouldReturn404WhenDoctorMissing() throws Exception {
        when(doctorService.getDoctor(999L))
                .thenThrow(new ResourceNotFoundException("Doctor not found with id: 999"));

        mockMvc.perform(get("/doctors/999"))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.status").value(404))
                .andExpect(jsonPath("$.error").value("Not Found"))
                .andExpect(jsonPath("$.message").value("Doctor not found with id: 999"));
    }

    @Test
    @DisplayName("POST /appointments returns 201 Created on valid booking")
    void shouldReturn201OnBookAppointment() throws Exception {
        var response = new AppointmentResponse(
                10L, 1L, "Dr. Ananya Reddy", "Cardiology", new BigDecimal("800.00"),
                1L, "Aarav Sharma", "9876543210",
                LocalDateTime.of(2027, 1, 5, 10, 30),
                AppointmentStatus.BOOKED, "Checkup", Instant.now());

        when(appointmentService.bookAppointment(any())).thenReturn(response);

        mockMvc.perform(post("/appointments")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "doctorId": 1,
                                  "patientId": 1,
                                  "appointmentTime": "2027-01-05T10:30:00",
                                  "reason": "Checkup"
                                }
                                """))
                .andExpect(status().isCreated())
                .andExpect(header().string("Location", "/appointments/10"))
                .andExpect(jsonPath("$.status").value("BOOKED"));
    }

    @Test
    @DisplayName("POST /appointments returns 400 when phone format is invalid")
    void shouldReturn400OnInvalidPhone() throws Exception {
        mockMvc.perform(post("/appointments")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "doctorId": 1,
                                  "patientName": "Aarav",
                                  "patientPhone": "12345",
                                  "appointmentTime": "2027-01-05T10:30:00"
                                }
                                """))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.status").value(400))
                .andExpect(jsonPath("$.fieldErrors.patientPhone").exists());
    }

    @Test
    @DisplayName("POST /appointments returns 409 Conflict when slot is already booked")
    void shouldReturn409OnSlotConflict() throws Exception {
        when(appointmentService.bookAppointment(any()))
                .thenThrow(new SlotConflictException("Doctor already has an appointment at this time"));

        mockMvc.perform(post("/appointments")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "doctorId": 1,
                                  "patientId": 2,
                                  "appointmentTime": "2027-01-05T10:30:00"
                                }
                                """))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.status").value(409))
                .andExpect(jsonPath("$.error").value("Conflict"))
                .andExpect(jsonPath("$.message").value("Doctor already has an appointment at this time"));
    }

    @Test
    @DisplayName("DELETE /appointments/{id} cancels appointment and returns 200")
    void shouldCancelAppointment() throws Exception {
        var response = new AppointmentResponse(
                10L, 1L, "Dr. Ananya Reddy", "Cardiology", new BigDecimal("800.00"),
                1L, "Aarav Sharma", "9876543210",
                LocalDateTime.of(2027, 1, 5, 10, 30),
                AppointmentStatus.CANCELLED, null, Instant.now());

        when(appointmentService.cancelAppointment(10L)).thenReturn(response);

        mockMvc.perform(delete("/appointments/10"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("CANCELLED"));
    }

    @Test
    @DisplayName("GET /doctors/{id}/availability returns free slots for date")
    void shouldReturnDoctorAvailability() throws Exception {
        var slot = new TimeSlotResponse("2027-01-05", "10:00", LocalDateTime.of(2027, 1, 5, 10, 0), false);
        when(doctorService.getDoctorAvailability(1L, LocalDate.of(2027, 1, 5)))
                .thenReturn(new DoctorAvailabilityResponse(1L, LocalDate.of(2027, 1, 5), List.of(slot)));

        mockMvc.perform(get("/doctors/1/availability").param("date", "2027-01-05"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.doctorId").value(1))
                .andExpect(jsonPath("$.slots[0].booked").value(false));
    }

    @Test
    @DisplayName("GET /doctors/stats returns appointment leaderboard")
    void shouldReturnDoctorStats() throws Exception {
        when(doctorService.getAppointmentCountsPerDoctor())
                .thenReturn(List.of(new DoctorAppointmentStatsResponse(4L, "Dr. Suresh Kumar", "Orthopedics", 12L)));

        mockMvc.perform(get("/doctors/stats"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].bookedAppointments").value(12));
    }

    @Test
    @DisplayName("GET /doctors/0 returns 400 validation error")
    void shouldReturn400ForNonPositiveDoctorId() throws Exception {
        mockMvc.perform(get("/doctors/0"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.status").value(400));
    }

    @Test
    @DisplayName("POST /appointments returns 400 on malformed JSON payload")
    void shouldReturn400OnMalformedJson() throws Exception {
        mockMvc.perform(post("/appointments")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{invalid-json"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.status").value(400));
    }

    @Test
    @DisplayName("GET /appointments returns 400 when service rejects missing parameters")
    void shouldReturn400WhenAppointmentQueryMissing() throws Exception {
        when(appointmentService.getAppointments(null, null))
                .thenThrow(new BadRequestException("Either patientId or phone query parameter is required"));

        mockMvc.perform(get("/appointments"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.status").value(400))
                .andExpect(jsonPath("$.message").value("Either patientId or phone query parameter is required"));
    }
}
