package com.bookmydoc.api.security;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.time.Clock;
import java.time.Instant;
import java.util.Base64;
import java.util.Map;
import java.util.Optional;
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.env.Environment;
import org.springframework.core.env.Profiles;
import org.springframework.stereotype.Service;

@Service
public class JwtService {

    private static final String HMAC_ALG = "HmacSHA256";
    private static final Base64.Encoder B64_URL_ENC = Base64.getUrlEncoder().withoutPadding();
    private static final Base64.Decoder B64_URL_DEC = Base64.getUrlDecoder();
    private static final TypeReference<Map<String, Object>> MAP_TYPE = new TypeReference<>() {};

    private final byte[] secretBytes;
    private final long ttlSeconds;
    private final ObjectMapper objectMapper;
    private final Clock clock;

    public JwtService(
            @Value("${app.jwt.secret:}") String configuredSecret,
            @Value("${app.jwt.ttl-seconds:86400}") long ttlSeconds,
            Environment environment,
            ObjectMapper objectMapper,
            Clock clock) {
        if (configuredSecret == null || configuredSecret.isBlank()) {
            if (environment.acceptsProfiles(Profiles.of("prod"))) {
                throw new IllegalStateException("APP_JWT_SECRET must be set in prod profile");
            }
            byte[] generated = new byte[32];
            new SecureRandom().nextBytes(generated);
            this.secretBytes = generated;
        } else {
            byte[] raw = configuredSecret.getBytes(StandardCharsets.UTF_8);
            if (raw.length < 32) {
                throw new IllegalArgumentException("APP_JWT_SECRET must be at least 32 bytes");
            }
            this.secretBytes = raw;
        }
        this.ttlSeconds = ttlSeconds;
        this.objectMapper = objectMapper;
        this.clock = clock;
    }

    public String issueToken(AuthenticatedPatient patient) {
        try {
            long now = Instant.now(clock).getEpochSecond();
            String header = B64_URL_ENC.encodeToString(
                    "{\"alg\":\"HS256\",\"typ\":\"JWT\"}".getBytes(StandardCharsets.UTF_8));
            Map<String, Object> claims = Map.of(
                    "sub", String.valueOf(patient.id()),
                    "name", patient.name(),
                    "phone", patient.phone(),
                    "iat", now,
                    "exp", now + ttlSeconds);
            String payload = B64_URL_ENC.encodeToString(objectMapper.writeValueAsBytes(claims));
            String signingInput = header + "." + payload;
            String signature = B64_URL_ENC.encodeToString(sign(signingInput));
            return signingInput + "." + signature;
        } catch (Exception ex) {
            throw new IllegalStateException("Failed to issue JWT", ex);
        }
    }

    public Optional<AuthenticatedPatient> verifyToken(String token) {
        try {
            String[] parts = token.split("\\.");
            if (parts.length != 3) {
                return Optional.empty();
            }
            String signingInput = parts[0] + "." + parts[1];
            byte[] expectedSig = sign(signingInput);
            byte[] actualSig = B64_URL_DEC.decode(parts[2]);
            if (!MessageDigest.isEqual(expectedSig, actualSig)) {
                return Optional.empty();
            }

            byte[] payloadBytes = B64_URL_DEC.decode(parts[1]);
            Map<String, Object> claims = objectMapper.readValue(payloadBytes, MAP_TYPE);
            long exp = ((Number) claims.get("exp")).longValue();
            if (Instant.now(clock).getEpochSecond() >= exp) {
                return Optional.empty();
            }

            Long id = Long.parseLong(String.valueOf(claims.get("sub")));
            String name = String.valueOf(claims.get("name"));
            String phone = String.valueOf(claims.get("phone"));
            return Optional.of(new AuthenticatedPatient(id, name, phone));
        } catch (Exception ex) {
            return Optional.empty();
        }
    }

    private byte[] sign(String input) throws Exception {
        Mac mac = Mac.getInstance(HMAC_ALG);
        mac.init(new SecretKeySpec(secretBytes, HMAC_ALG));
        return mac.doFinal(input.getBytes(StandardCharsets.UTF_8));
    }
}
