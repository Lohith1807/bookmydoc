package com.bookmydoc.api.repository;

import com.bookmydoc.api.model.Appointment;
import com.bookmydoc.api.model.AppointmentStatus;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;

public interface AppointmentRepository extends JpaRepository<Appointment, Long> {

    @EntityGraph(attributePaths = {"doctor", "patient"})
    List<Appointment> findByPatientIdOrderByAppointmentTimeDesc(Long patientId);

    @EntityGraph(attributePaths = {"doctor", "patient"})
    List<Appointment> findByPatientPhoneOrderByAppointmentTimeDesc(String phone);

    @EntityGraph(attributePaths = {"doctor", "patient"})
    Optional<Appointment> findWithDetailsById(Long id);

    List<Appointment> findByDoctorIdAndStatusAndAppointmentTimeBetweenOrderByAppointmentTimeAsc(
            Long doctorId,
            AppointmentStatus status,
            LocalDateTime start,
            LocalDateTime end);

    boolean existsByDoctorIdAndAppointmentTimeAndStatus(
            Long doctorId,
            LocalDateTime appointmentTime,
            AppointmentStatus status);
}
