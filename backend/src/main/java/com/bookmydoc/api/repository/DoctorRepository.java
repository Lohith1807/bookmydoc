package com.bookmydoc.api.repository;

import com.bookmydoc.api.dto.DoctorAppointmentStatsResponse;
import com.bookmydoc.api.model.Doctor;
import jakarta.persistence.LockModeType;
import java.util.List;
import java.util.Optional;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface DoctorRepository extends JpaRepository<Doctor, Long> {

    Page<Doctor> findBySpecialtyIgnoreCase(String specialty, Pageable pageable);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT d FROM Doctor d WHERE d.id = :id")
    Optional<Doctor> findByIdForUpdate(@Param("id") Long id);

    @Query("""
            SELECT new com.bookmydoc.api.dto.DoctorAppointmentStatsResponse(
                d.id, d.name, d.specialty, COUNT(a.id)
            )
            FROM Doctor d
            LEFT JOIN Appointment a
                ON a.doctor = d AND a.status = com.bookmydoc.api.model.AppointmentStatus.BOOKED
            GROUP BY d.id, d.name, d.specialty
            ORDER BY COUNT(a.id) DESC, d.id ASC
            """)
    List<DoctorAppointmentStatsResponse> findAppointmentCountsByDoctor();
}
