package demo;

import jakarta.validation.constraints.*;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.WebApplicationType;
import org.springframework.boot.context.properties.*;
import org.springframework.boot.context.properties.bind.DefaultValue;
import org.springframework.context.annotation.*;
import org.springframework.validation.annotation.Validated;

/** Which settings does the program really get? */
@Configuration
public class Settings {
    @ConfigurationProperties("mail")
    public record Loose(String host, Integer port, String from) {}

    @Validated
    @ConfigurationProperties(prefix = "mail", ignoreUnknownFields = false)
    public record Strict(@NotBlank String host, @NotNull @DefaultValue("587") Integer port, @NotBlank String from) {}

    @Profile("!strict") @Configuration @EnableConfigurationProperties(Loose.class)
    static class UseLoose {}

    @Profile("strict") @Configuration @EnableConfigurationProperties(Strict.class)
    static class UseStrict {}

    public static void main(String[] args) {
        var spring = new SpringApplication(Settings.class);
        spring.setWebApplicationType(WebApplicationType.NONE);
        try (var app = spring.run(args)) {
            var strict = app.getBeanProvider(Strict.class).getIfAvailable();
            System.out.println("  " + (strict != null ? strict : app.getBean(Loose.class)));
        }
    }
}
