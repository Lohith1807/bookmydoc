package com.bookmydoc.api.config;

import io.swagger.v3.oas.models.OpenAPI;
import io.swagger.v3.oas.models.info.Info;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration(proxyBeanMethods = false)
public class OpenApiConfig {

    @Bean
    OpenAPI bookMyDocOpenApi() {
        return new OpenAPI()
                .info(new Info()
                        .title("BookMyDOC Appointment Booking API")
                        .version("1.0.0")
                        .description("REST API for browsing doctors, viewing slot availability, and booking or cancelling appointments safely."));
    }
}
