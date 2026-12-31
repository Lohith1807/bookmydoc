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
import com.bookmydoc.api.exception.ResourceNotFoundException;
import com.bookmydoc.api.exception.SlotConflictException;
import com.bookmydoc.api.model.Appointment;
import com.bookmydoc.api.model.AppointmentStatus;
import com.bookmydoc.api.model.Doctor;
import com.bookmydoc.api.model.Patient;
import com.bookmydoc.api.repository.AppointmentRepository;
import com.bookmydoc.api.repository.DoctorRepository;
import com.bookmydoc.api.repository.PatientRepository;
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

    @BeforeEach
    void setUp() {
        service = new AppointmentService(appointmentRepository, doctorRepository, patientRepository, FIXED_CLOCK);
        doctor = new Doctor("Dr. Ananya Reddy", "Cardiology", new BigDecimal("800.00"), 12, true);
        doctor.setId(1L);
        patient = new Patient("Aarav Sharma", "9876543210", "aarav@example.com");
        patient.setId(1L);
    }

    @Test
    @DisplayName("Should book appointment successfully when slot is free and in the future")
    void shouldBookAppointmentSuccessfully() {
        LocalDateTime slotTime = LocalDateTime.of(2027, 1, 5, 10, 30);
        var request = new CreateAppointmentRequest(1L, 1L, null, null, slotTime, "Routine checkup");

        when(doctorRepository.findByIdForUpdate(1L)).thenReturn(Optional.of(doctor));
        when(patientRepository.findById(1L)).thenReturn(Optional.of(patient));
        when(appointmentRepository.existsByDoctorIdAndAppointmentTimeAndStatus(1L, slotTime, AppointmentStatus.BOOKED))
                .thenReturn(false);
        when(appointmentRepository.saveAndFlush(any(Appointment.class))).thenAnswer(inv -> {
            Appointment saved = inv.getArgument(0);
            saved.setId(42L);
            return saved;
        });

        AppointmentResponse response = service.bookAppointment(request);

        assertThat(response.id()).isEqualTo(42L);
        assertThat(response.doctorId()).isEqualTo(1L);
        assertThat(response.patientId()).isEqualTo(1L);
        assertThat(response.status()).isEqualTo(AppointmentStatus.BOOKED);
        assertThat(response.reason()).isEqualTo("Routine checkup");
    }

    @Test
    @DisplayName("Should create new patient when booking with name and phone")
    void shouldCreatePatientInlineWhenBookingByPhone() {
        LocalDateTime slotTime = LocalDateTime.of(2027, 1, 5, 11, 0);
        var request = new CreateAppointmentRequest(1L, null, "Maya Rao", "9123456789", slotTime, null);

        when(doctorRepository.findByIdForUpdate(1L)).thenReturn(Optional.of(doctor));
        when(patientRepository.findByPhone("9123456789")).thenReturn(Optional.empty());
        when(patientRepository.save(any(Patient.class))).thenAnswer(inv -> {
            Patient p = inv.getArgument(0);
            p.setId(9L);
            return p;
        });
        when(appointmentRepository.existsByDoctorIdAndAppointmentTimeAndStatus(1L, slotTime, AppointmentStatus.BOOKED))
                .thenReturn(false);
        when(appointmentRepository.saveAndFlush(any(Appointment.class))).thenAnswer(inv -> {
            Appointment a = inv.getArgument(0);
            a.setId(100L);
            return a;
        });

        AppointmentResponse response = service.bookAppointment(request);

        assertThat(response.patientId()).isEqualTo(9L);
        assertThat(response.patientName()).isEqualTo("Maya Rao");
        assertThat(response.patientPhone()).isEqualTo("9123456789");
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

        assertThatThrownBy(() -> service.bookAppointment(request))
                .isInstanceOf(SlotConflictException.class)
                .hasMessageContaining("already has an appointment");

        verify(appointmentRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("Should reject booking in the past")
    void shouldRejectPastBooking() {
        LocalDateTime pastTime = LocalDateTime.of(2026, 12, 31, 10, 0);
        var request = new CreateAppointmentRequest(1L, 1L, null, null, pastTime, null);

        assertThatThrownBy(() -> service.bookAppointment(request))
                .isInstanceOf(BadRequestException.class)
                .hasMessageContaining("future");

        verify(doctorRepository, never()).findByIdForUpdate(any());
    }

    @Test
    @DisplayName("Should throw ResourceNotFoundException when doctor does not exist")
    void shouldThrowWhenDoctorMissing() {
        LocalDateTime slotTime = LocalDateTime.of(2027, 1, 5, 10, 30);
        var request = new CreateAppointmentRequest(99L, 1L, null, null, slotTime, null);

        when(doctorRepository.findByIdForUpdate(99L)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> service.bookAppointment(request))
                .isInstanceOf(ResourceNotFoundException.class)
                .hasMessageContaining("Doctor not found");
    }

    @Test
    @DisplayName("Should cancel an existing appointment")
    void shouldCancelAppointment() {
        Appointment existing = new Appointment(doctor, patient, LocalDateTime.of(2027, 1, 5, 10, 30), "Checkup");
        existing.setId(7L);
        when(appointmentRepository.findWithDetailsById(7L)).thenReturn(Optional.of(existing));
        when(appointmentRepository.save(existing)).thenReturn(existing);

        AppointmentResponse response = service.cancelAppointment(7L);

        assertThat(response.status()).isEqualTo(AppointmentStatus.CANCELLED);
    }

    @Test
    @DisplayName("Should map DataIntegrityViolationException on save to SlotConflictException")
    void shouldMapConstraintViolationToConflict() {
        LocalDateTime slotTime = LocalDateTime.of(2027, 1, 5, 10, 30);
        var request = new CreateAppointmentRequest(1L, 1L, null, null, slotTime, null);

        when(doctorRepository.findByIdForUpdate(1L)).thenReturn(Optional.of(doctor));
        when(patientRepository.findById(1L)).thenReturn(Optional.of(patient));
        when(appointmentRepository.existsByDoctorIdAndAppointmentTimeAndStatus(1L, slotTime, AppointmentStatus.BOOKED))
                .thenReturn(false);
        when(appointmentRepository.saveAndFlush(any(Appointment.class)))
                .thenThrow(new DataIntegrityViolationException("uq_appointments_active_slot"));

        assertThatThrownBy(() -> service.bookAppointment(request))
                .isInstanceOf(SlotConflictException.class);
    }

    @Test
    @DisplayName("Should reject getAppointments when neither patientId nor phone is supplied")
    void shouldRejectMissingPatientLookupParams() {
        assertThatThrownBy(() -> service.getAppointments(null, null))
                .isInstanceOf(BadRequestException.class)
                .hasMessageContaining("patientId or phone");
    }

    @Test
    @DisplayName("Should reject getAppointments when phone is not 10 digits")
    void shouldRejectMalformedPhoneLookup() {
        assertThatThrownBy(() -> service.getAppointments(null, "123"))
                .isInstanceOf(BadRequestException.class)
                .hasMessageContaining("10 digits");
    }

    @Test
    @DisplayName("Should return appointments for an existing patientId")
    void shouldListAppointmentsForPatient() {
        Appointment existing = new Appointment(doctor, patient, LocalDateTime.of(2027, 1, 5, 10, 30), "Checkup");
        existing.setId(7L);
        when(patientRepository.existsById(1L)).thenReturn(true);
        when(appointmentRepository.findByPatientIdOrderByAppointmentTimeDesc(1L)).thenReturn(List.of(existing));

        List<AppointmentResponse> result = service.getAppointments(1L, null);

        assertThat(result).hasSize(1);
        assertThat(result.get(0).doctorName()).isEqualTo("Dr. Ananya Reddy");
    }
}
