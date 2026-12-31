package com.bookmydoc.api.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.when;

import com.bookmydoc.api.dto.DoctorDetailResponse;
import com.bookmydoc.api.dto.TimeSlotResponse;
import com.bookmydoc.api.exception.BadRequestException;
import com.bookmydoc.api.model.Appointment;
import com.bookmydoc.api.model.AppointmentStatus;
import com.bookmydoc.api.model.Doctor;
import com.bookmydoc.api.model.Patient;
import com.bookmydoc.api.repository.AppointmentRepository;
import com.bookmydoc.api.repository.DoctorRepository;
import java.math.BigDecimal;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Optional;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class DoctorServiceTest {

    private static final Clock FIXED_CLOCK =
            Clock.fixed(Instant.parse("2027-01-01T09:00:00Z"), ZoneOffset.UTC);

    @Mock
    private DoctorRepository doctorRepository;

    @Mock
    private AppointmentRepository appointmentRepository;

    private DoctorService doctorService;

    @BeforeEach
    void setUp() {
        SlotAvailabilityService slotAvailabilityService =
                new SlotAvailabilityService(appointmentRepository, FIXED_CLOCK);
        doctorService = new DoctorService(doctorRepository, slotAvailabilityService, FIXED_CLOCK);
    }

    @Test
    @DisplayName("Should return sorted slots with booked flags marked accurately")
    void shouldBuildSortedUpcomingSlotsWithBookedState() {
        Doctor doctor = new Doctor("Dr. Ananya Reddy", "Cardiology", new BigDecimal("800.00"), 12, true);
        doctor.setId(1L);
        Patient patient = new Patient("Aarav", "9876543210", null);
        LocalDateTime bookedTime = LocalDateTime.of(2027, 1, 2, 10, 30);
        Appointment booked = new Appointment(doctor, patient, bookedTime, null);

        when(doctorRepository.findById(1L)).thenReturn(Optional.of(doctor));
        when(appointmentRepository.findByDoctorIdAndStatusAndAppointmentTimeBetweenOrderByAppointmentTimeAsc(
                eq(1L), eq(AppointmentStatus.BOOKED), any(), any()))
                .thenReturn(List.of(booked));

        DoctorDetailResponse detail = doctorService.getDoctor(1L);

        assertThat(detail.slots()).hasSize(12);
        assertThat(detail.slots())
                .filteredOn(TimeSlotResponse::booked)
                .extracting(TimeSlotResponse::appointmentTime)
                .containsExactly(bookedTime);
    }

    @Test
    @DisplayName("Should return empty slots when doctor does not accept bookings")
    void shouldReturnEmptySlotsWhenDoctorDisabled() {
        Doctor doctor = new Doctor("Dr. Kiran Patel", "General Medicine", new BigDecimal("400.00"), 6, false);
        doctor.setId(6L);
        when(doctorRepository.findById(6L)).thenReturn(Optional.of(doctor));

        DoctorDetailResponse detail = doctorService.getDoctor(6L);

        assertThat(detail.slots()).isEmpty();
    }

    @Test
    @DisplayName("Should return only free slots for availability endpoint on a future date")
    void shouldReturnOnlyFreeSlotsForDate() {
        Doctor doctor = new Doctor("Dr. Ananya Reddy", "Cardiology", new BigDecimal("800.00"), 12, true);
        doctor.setId(1L);
        Patient patient = new Patient("Aarav", "9876543210", null);
        LocalDate targetDate = LocalDate.of(2027, 1, 2);
        Appointment booked = new Appointment(doctor, patient, LocalDateTime.of(2027, 1, 2, 10, 0), null);

        when(doctorRepository.findById(1L)).thenReturn(Optional.of(doctor));
        when(appointmentRepository.findByDoctorIdAndStatusAndAppointmentTimeBetweenOrderByAppointmentTimeAsc(
                eq(1L), eq(AppointmentStatus.BOOKED), any(), any()))
                .thenReturn(List.of(booked));

        var availability = doctorService.getDoctorAvailability(1L, targetDate);

        assertThat(availability.slots()).hasSize(3);
        assertThat(availability.slots()).noneMatch(TimeSlotResponse::booked);
    }

    @Test
    @DisplayName("Should reject unsupported sortBy parameter")
    void shouldRejectUnsupportedSortField() {
        assertThatThrownBy(() -> doctorService.listDoctors(null, 0, 10, "password", "asc"))
                .isInstanceOf(BadRequestException.class)
                .hasMessageContaining("Unsupported sortBy");
    }
}
