package com.bookmydoc.api;

import static org.assertj.core.api.Assertions.assertThat;

import com.bookmydoc.api.dto.AppointmentResponse;
import com.bookmydoc.api.dto.CreateAppointmentRequest;
import com.bookmydoc.api.model.AppointmentStatus;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.Callable;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.client.TestRestTemplate;
import org.springframework.boot.testcontainers.service.connection.ServiceConnection;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;

@Testcontainers
@ActiveProfiles("test")
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
class BookingIntegrationIT {

    @Container
    @ServiceConnection
    static PostgreSQLContainer<?> postgres = new PostgreSQLContainer<>("postgres:17-alpine");

    @Autowired
    private TestRestTemplate restTemplate;

    @Test
    @DisplayName("Concurrent bookings for the same doctor and slot allow exactly one winner")
    void concurrentBookingsAllowOnlyOneWinner() throws Exception {
        LocalDateTime contestedSlot = LocalDateTime.now().plusDays(10).withHour(11).withMinute(0).withSecond(0).withNano(0);
        int threads = 5;
        CountDownLatch ready = new CountDownLatch(threads);
        CountDownLatch go = new CountDownLatch(1);
        ExecutorService pool = Executors.newFixedThreadPool(threads);

        List<Callable<Integer>> tasks = new ArrayList<>();
        for (int i = 0; i < threads; i++) {
            final long patientId = (i % 3) + 1L;
            tasks.add(() -> {
                ready.countDown();
                go.await();
                var req = new CreateAppointmentRequest(1L, patientId, null, null, contestedSlot, "Concurrent test");
                ResponseEntity<String> res = restTemplate.postForEntity("/appointments", req, String.class);
                return res.getStatusCode().value();
            });
        }

        List<Future<Integer>> futures = new ArrayList<>();
        for (Callable<Integer> task : tasks) {
            futures.add(pool.submit(task));
        }
        ready.await();
        go.countDown();

        List<Integer> statuses = new ArrayList<>();
        for (Future<Integer> f : futures) {
            statuses.add(f.get());
        }
        pool.shutdown();

        assertThat(statuses.stream().filter(s -> s == 201).count()).isEqualTo(1);
        assertThat(statuses.stream().filter(s -> s == 409).count()).isEqualTo(threads - 1);
    }

    @Test
    @DisplayName("Cancelling an appointment frees the slot for rebooking")
    void cancelFreesSlotForRebooking() {
        LocalDateTime slot = LocalDateTime.now().plusDays(12).withHour(16).withMinute(0).withSecond(0).withNano(0);
        var firstReq = new CreateAppointmentRequest(3L, 1L, null, null, slot, "First booking");
        ResponseEntity<AppointmentResponse> created = restTemplate.postForEntity("/appointments", firstReq, AppointmentResponse.class);
        assertThat(created.getStatusCode()).isEqualTo(HttpStatus.CREATED);
        Long appointmentId = created.getBody().id();

        ResponseEntity<AppointmentResponse> cancelled = restTemplate.exchange(
                "/appointments/" + appointmentId,
                HttpMethod.DELETE,
                null,
                AppointmentResponse.class);
        assertThat(cancelled.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(cancelled.getBody().status()).isEqualTo(AppointmentStatus.CANCELLED);

        var secondReq = new CreateAppointmentRequest(3L, 2L, null, null, slot, "Rebooked");
        ResponseEntity<AppointmentResponse> rebooked = restTemplate.postForEntity("/appointments", secondReq, AppointmentResponse.class);
        assertThat(rebooked.getStatusCode()).isEqualTo(HttpStatus.CREATED);
    }
}
