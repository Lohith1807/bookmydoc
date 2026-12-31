package com.bookmydoc.api.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.bookmydoc.api.dto.AppointmentResponse;
import com.bookmydoc.api.dto.CreateAppointmentRequest;
import com.bookmydoc.api.exception.BadRequestException;
import com.bookmydoc.api.exception.ForbiddenException;
import com.bookmydoc.api.exception.ResourceNotFoundException;
import com.bookmydoc.api.exception.SlotConflictException;
import com.bookmydoc.api.model.Appointment;
import com.bookmydoc.api.model.AppointmentStatus;
import com.bookmydoc.api.model.Doctor;
import com.bookmydoc.api.model.Patient;
import com.bookmydoc.api.repository.AppointmentRepository;
import com.bookmydoc.api.repository.DoctorRepository;
import com.bookmydoc.api.repository.PatientRepository;
import com.bookmydoc.api.security.AuthenticatedPatient;
import java.math.BigDecimal;
import java.time.Clock;
import java.time.Instant;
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
import org.springframework.dao.DataIntegrityViolationException;

@ExtendWith(MockitoExtension.class)
class AppointmentServiceTest {

    private static final Clock FIXED_CLOCK =
            Clock.fixed(Instant.parse("2027-01-01T09:00:00Z"), ZoneOffset.UTC);

    @Mock
    private AppointmentRepository appointmentRepository;

    @Mock
    private DoctorRepository doctorRepository;

    @Mock
    private PatientRepository patientRepository;

    private AppointmentService service;
    private Doctor doctor;
    private Patient patient;
    private AuthenticatedPatient currentPatient;

    @BeforeEach
    void setUp() {
        service = new AppointmentService(appointmentRepository, doctorRepository, patientRepository, FIXED_CLOCK);
        doctor = new Doctor("Dr. Ananya Reddy", "Cardiology", new BigDecimal("800.00"), 12, true);
        doctor.setId(1L);
        patient = new Patient("Aarav Sharma", "9876543210", "aarav@example.com");
        patient.setId(1L);
        currentPatient = new AuthenticatedPatient(1L, "Aarav Sharma", "9876543210");
    }

    @Test
    @DisplayName("Should book appointment successfully for authenticated patient")
    void shouldBookAppointmentSuccessfully() {
        LocalDateTime slotTime = LocalDateTime.of(2027, 1, 5, 10, 30);
        var request = new CreateAppointmentRequest(1L, null, null, null, slotTime, "Routine checkup");

        when(doctorRepository.findByIdForUpdate(1L)).thenReturn(Optional.of(doctor));
        when(patientRepository.findById(1L)).thenReturn(Optional.of(patient));
        when(appointmentRepository.existsByDoctorIdAndAppointmentTimeAndStatus(1L, slotTime, AppointmentStatus.BOOKED))
                .thenReturn(false);
        when(appointmentRepository.saveAndFlush(any(Appointment.class))).thenAnswer(inv -> {
            Appointment saved = inv.getArgument(0);
            saved.setId(42L);
            return saved;
        });

        AppointmentResponse response = service.bookAppointment(request, currentPatient);

        assertThat(response.id()).isEqualTo(42L);
        assertThat(response.doctorId()).isEqualTo(1L);
        assertThat(response.patientId()).isEqualTo(1L);
        assertThat(response.status()).isEqualTo(AppointmentStatus.BOOKED);
        assertThat(response.reason()).isEqualTo("Routine checkup");
    }

    @Test
    @DisplayName("Should reject booking on behalf of another patientId")
    void shouldRejectImpersonatedBooking() {
        LocalDateTime slotTime = LocalDateTime.of(2027, 1, 5, 11, 0);
        var request = new CreateAppointmentRequest(1L, 99L, null, null, slotTime, null);

        assertThatThrownBy(() -> service.bookAppointment(request, currentPatient))
                .isInstanceOf(ForbiddenException.class);
        verify(doctorRepository, never()).findByIdForUpdate(any());
    }

    @Test
    @DisplayName("Should reject double booking for the same doctor and slot")
    void shouldRejectDoubleBooking() {
        LocalDateTime slotTime = LocalDateTime.of(2027, 1, 5, 10, 30);
        var request = new CreateAppointmentRequest(1L, 1L, null, null, slotTime, null);

        when(doctorRepository.findByIdForUpdate(1L)).thenReturn(Optional.of(doctor));
        when(patientRepository.findById(1L)).thenReturn(Optional.of(patient));
        when(appointmentRepository.existsByDoctorIdAndAppointmentTimeAndStatus(1L, slotTime, AppointmentStatus.BOOKED))
                .thenReturn(true);

        assertThatThrownBy(() -> service.bookAppointment(request, currentPatient))
                .isInstanceOf(SlotConflictException.class)
                .hasMessageContaining("already has an appointment");

        verify(appointmentRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("Should reject booking in the past")
    void shouldRejectPastBooking() {
        LocalDateTime pastTime = LocalDateTime.of(2026, 12, 31, 10, 0);
        var request = new CreateAppointmentRequest(1L, null, null, null, pastTime, null);

        assertThatThrownBy(() -> service.bookAppointment(request, currentPatient))
                .isInstanceOf(BadRequestException.class)
                .hasMessageContaining("future");

        verify(doctorRepository, never()).findByIdForUpdate(any());
    }

    @Test
    @DisplayName("Should throw ResourceNotFoundException when doctor does not exist")
    void shouldThrowWhenDoctorMissing() {
        LocalDateTime slotTime = LocalDateTime.of(2027, 1, 5, 10, 30);
        var request = new CreateAppointmentRequest(99L, null, null, null, slotTime, null);

        when(doctorRepository.findByIdForUpdate(99L)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> service.bookAppointment(request, currentPatient))
                .isInstanceOf(ResourceNotFoundException.class)
                .hasMessageContaining("Doctor not found");
    }

    @Test
    @DisplayName("Should cancel own appointment")
    void shouldCancelOwnAppointment() {
        Appointment existing = new Appointment(doctor, patient, LocalDateTime.of(2027, 1, 5, 10, 30), "Checkup");
        existing.setId(7L);
        when(appointmentRepository.findWithDetailsById(7L)).thenReturn(Optional.of(existing));
        when(appointmentRepository.save(existing)).thenReturn(existing);

        AppointmentResponse response = service.cancelAppointment(7L, currentPatient);

        assertThat(response.status()).isEqualTo(AppointmentStatus.CANCELLED);
    }

    @Test
    @DisplayName("Should reject cancelling another patient's appointment")
    void shouldRejectCancellingOtherPatientsAppointment() {
        Patient other = new Patient("Priya Nair", "9876543211", null);
        other.setId(2L);
        Appointment existing = new Appointment(doctor, other, LocalDateTime.of(2027, 1, 5, 10, 30), "Checkup");
        existing.setId(8L);
        when(appointmentRepository.findWithDetailsById(8L)).thenReturn(Optional.of(existing));

        assertThatThrownBy(() -> service.cancelAppointment(8L, currentPatient))
                .isInstanceOf(ForbiddenException.class);
        verify(appointmentRepository, never()).save(any());
    }

    @Test
    @DisplayName("Should map DataIntegrityViolationException on save to SlotConflictException")
    void shouldMapConstraintViolationToConflict() {
        LocalDateTime slotTime = LocalDateTime.of(2027, 1, 5, 10, 30);
        var request = new CreateAppointmentRequest(1L, null, null, null, slotTime, null);

        when(doctorRepository.findByIdForUpdate(1L)).thenReturn(Optional.of(doctor));
        when(patientRepository.findById(1L)).thenReturn(Optional.of(patient));
        when(appointmentRepository.existsByDoctorIdAndAppointmentTimeAndStatus(1L, slotTime, AppointmentStatus.BOOKED))
                .thenReturn(false);
        when(appointmentRepository.saveAndFlush(any(Appointment.class)))
                .thenThrow(new DataIntegrityViolationException("uq_appointments_active_slot"));

        assertThatThrownBy(() -> service.bookAppointment(request, currentPatient))
                .isInstanceOf(SlotConflictException.class);
    }

    @Test
    @DisplayName("Should reject viewing another patient's appointments by phone or patientId")
    void shouldRejectOtherPatientsLookup() {
        assertThatThrownBy(() -> service.getAppointments(2L, null, currentPatient))
                .isInstanceOf(ForbiddenException.class);
        assertThatThrownBy(() -> service.getAppointments(null, "9999999999", currentPatient))
                .isInstanceOf(ForbiddenException.class);
    }

    @Test
    @DisplayName("Should return only the authenticated patient's appointments")
    void shouldListAppointmentsForAuthenticatedPatient() {
        Appointment existing = new Appointment(doctor, patient, LocalDateTime.of(2027, 1, 5, 10, 30), "Checkup");
        existing.setId(7L);
        when(appointmentRepository.findByPatientIdOrderByAppointmentTimeDesc(1L)).thenReturn(List.of(existing));

        List<AppointmentResponse> result = service.getAppointments(null, null, currentPatient);

        assertThat(result).hasSize(1);
        assertThat(result.get(0).doctorName()).isEqualTo("Dr. Ananya Reddy");
    }
}
