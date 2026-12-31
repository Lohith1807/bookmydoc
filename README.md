# BookMyDOC — Full-Stack Doctor Discovery & Appointment Booking

Full-stack implementation combining a **Java Spring Boot + PostgreSQL** backend (`backend/`), a **Supabase PostgreSQL + Edge Function** cloud backend (`supabase/`), and a **Flutter** mobile/web frontend (`frontend/`).

### Live Deployment
- **Frontend (Vercel)**: `https://bookmydoc-lohith-reddy-s-projects.vercel.app`
- **Backend API & PostgreSQL (Supabase)**: `https://zlcorfduydyfgawjfxyr.supabase.co/functions/v1/bookmydoc-api`

---

## Architecture Overview

- **Backend (`backend/`)**: **Stateless** REST API built with **Java 21** (Spring Boot **3.5.16**, Spring Data JPA, Flyway, PostgreSQL 17, Spring Security, Springdoc OpenAPI). No HTTP sessions are maintained on the server; every request is validated, transactional, and backed by PostgreSQL.
- **Frontend (`frontend/`)**: **Stateful** Flutter client using **Provider** (`DoctorProvider`, `DoctorDetailProvider`, `AppointmentProvider`, `ThemeProvider`), connected live to the Spring Boot API.

### Data Structures & Algorithms Used
1. **PostgreSQL Partial Unique Index + Pessimistic Row Lock**:
   - `uq_appointments_active_slot ON appointments (doctor_id, appointment_time) WHERE status = 'BOOKED'` enforces $O(\log N)$ uniqueness at the storage engine level while letting `CANCELLED` slots be rebooked.
   - `SELECT ... FOR UPDATE` (`@Lock(LockModeType.PESSIMISTIC_WRITE)`) on the doctor row serializes concurrent booking attempts within the service transaction.
2. **Slot Availability Merging (`SlotAvailabilityService`)**:
   - Booked timestamps are indexed into a `HashSet<LocalDateTime>` ($O(1)$ lookup) and merged with the clinic schedule in a `TreeSet<LocalDateTime>` ($O(S \log S)$ sorted output).
3. **Frontend Search, Specialty Indexing & Date Grouping**:
   - Unique specialties are sorted in a `SplayTreeSet<String>`, search input is debounced (250 ms), and doctor time slots are grouped and chronologically ordered using `SplayTreeMap<String, List<TimeSlot>>` (balanced BST).

---

## Database Schema (Flyway Migrations)

Migrations live in `backend/src/main/resources/db/migration/`:
- `V1__init_schema.sql`:
  - `doctors` (`id`, `name`, `specialty`, `consultation_fee`, `experience_years`, `accepts_bookings`, `created_at`) + `LOWER(specialty)` index.
  - `patients` (`id`, `name`, `phone`, `email`, `created_at`) + unique index on `phone` and partial unique index on `LOWER(email)`.
  - `appointments` (`id`, `doctor_id`, `patient_id`, `appointment_time`, `status`, `reason`, `created_at`) + partial unique index `uq_appointments_active_slot` (`WHERE status = 'BOOKED'`) + composite indexes for patient history and doctor availability.
- `V2__seed_data.sql`:
  - Seeds 6 doctors (matching the assessment dataset, including `Dr. Suresh Kumar` with all upcoming slots booked and `Dr. Kiran Patel` with `accepts_bookings = false` for zero slots) and 3 patients (`Aarav Sharma`, `Priya Nair`, `Rohan Gupta`).

---

## Preventing Double Booking Under Concurrency

1. **Pessimistic Lock**: `AppointmentService.bookAppointment` executes inside `@Transactional` and acquires a `FOR UPDATE` row lock on the target doctor via `DoctorRepository.findByIdForUpdate(doctorId)`. Concurrent requests for the same doctor serialize at this lock.
2. **Pre-insert Check**: Checks `existsByDoctorIdAndAppointmentTimeAndStatus(..., BOOKED)` and throws `SlotConflictException` -> `409 Conflict`.
3. **Database Constraint Backstop**: Even across multiple API replicas or unexpected race conditions, PostgreSQL rejects a second active `BOOKED` row via `uq_appointments_active_slot`, and `GlobalExceptionHandler` translates `DataIntegrityViolationException` into `409 Conflict`.
4. **Slot Re-use on Cancel**: `DELETE /appointments/{id}` updates `status = 'CANCELLED'`. Because the unique index is partial (`WHERE status = 'BOOKED'`), the cancelled slot immediately becomes bookable again.

---

## Prerequisites & Running Locally

### 1. Environment Configuration (Secrets)
Copy `.env.example` to `.env` and set your own password (`.env` is gitignored and never committed):
```bash
cp .env.example .env
```

### 2. Run Backend + PostgreSQL with Docker Compose (One Command)
```bash
docker compose up --build -d
```
- API base URL: `http://localhost:8080`
- Swagger UI (dev profile): `http://localhost:8080/swagger-ui.html`
- Health check: `http://localhost:8080/actuator/health`

Or run only PostgreSQL in Docker and Spring Boot with the Maven wrapper:
```bash
docker compose up -d postgres
cd backend
./mvnw spring-boot:run   # Windows: .\mvnw.cmd spring-boot:run
```

### 3. Run Backend Tests
```bash
cd backend
./mvnw test      # Runs unit + @WebMvcTest slice tests (no Docker needed)
./mvnw verify    # Also runs Testcontainers PostgreSQL concurrency & lifecycle ITs (requires Docker)
```

### 4. Run Flutter Frontend
Prerequisites: Flutter SDK (`>=3.4.0`) + Android emulator or device.
```bash
cd frontend
flutter create . --platforms=android
flutter pub get
flutter test
flutter run
```
- Android emulator connects automatically to `http://10.0.2.2:8080`.
- For physical devices or web/desktop, pass a custom URL:
  ```bash
  flutter run --dart-define=API_BASE_URL=http://<YOUR_LAN_IP>:8080
  ```

---

## API Reference & Example `curl` Requests

### List Doctors (with optional specialty, pagination & sorting)
```bash
curl -s "http://localhost:8080/doctors"
curl -s "http://localhost:8080/doctors?specialty=Cardiology&page=0&size=5&sortBy=fee&sortDir=asc"
```

### Get Doctor Detail & Upcoming Slots
```bash
curl -s "http://localhost:8080/doctors/1"
```

### Get Free Slots for a Date (Bonus)
```bash
curl -s "http://localhost:8080/doctors/1/availability?date=2027-01-05"
```

### Get Appointments per Doctor Leaderboard (Bonus)
```bash
curl -s "http://localhost:8080/doctors/stats"
```

### Book Appointment (`patientId` or inline `patientName` + `patientPhone`)
```bash
curl -i -X POST "http://localhost:8080/appointments" \
  -H "Content-Type: application/json" \
  -d '{
    "doctorId": 1,
    "patientId": 2,
    "appointmentTime": "2027-01-05T10:30:00",
    "reason": "Routine checkup"
  }'
```

### List Patient Appointments (`patientId` or `phone`)
```bash
curl -s "http://localhost:8080/appointments?patientId=1"
curl -s "http://localhost:8080/appointments?phone=9876543210"
```

### Cancel Appointment (Frees Slot)
```bash
curl -i -X DELETE "http://localhost:8080/appointments/1"
```

---

## Choices, Assumptions & Next Steps

- **State Management (Flutter)**: Chose `Provider` (`ChangeNotifier`) because it minimizes boilerplate while cleanly separating API I/O (`services/`), UI state (`providers/`), and presentation (`screens/`, `widgets/`).
- **Patient Identity Bridging**: The backend assessment specifies `patientId`, while the mobile booking form captures `name`, `phone` (10 digits), and optional `reason`. Supporting both `patientId` and find-or-create by `patientPhone` inside `POST /appointments` keeps direct API clients and the mobile app 100% compatible without requiring authentication.
- **Unfinished / Verification Note**: Flutter SDK was not installed in the build environment used to author this repository, so `flutter test` and emulator screenshots could not be captured here; run `flutter test` and `flutter run` locally to verify and capture screenshots for submission.
- **Next Steps**:
  1. Run `flutter create . --platforms=android`, `flutter test`, and capture 2–3 emulator screenshots.
  2. Run `backend/mvnw verify` with Docker running to execute `BookingIntegrationIT` against PostgreSQL.
  3. Add doctor-specific working hours and JWT/OTP authentication if moving to production.
