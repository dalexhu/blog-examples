package demo;

import java.util.concurrent.TimeoutException;
import org.slf4j.*;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.WebApplicationType;
import org.springframework.context.annotation.Configuration;

/** Four ways to log a failure, and a user who puts a line break into a name. Argument: which one. */
@Configuration
public class Logs {
    static final Logger log = LoggerFactory.getLogger("app");

    public static void main(String[] args) throws Exception {
        var spring = new SpringApplication(Logs.class);
        spring.setWebApplicationType(WebApplicationType.NONE);
        spring.run(args).close();
        switch (args[0]) {
            case "message" -> { try { save(); } catch (Exception e) { log.error("Save failed: id={}, error={}", 7, e.getMessage()); } }
            case "exception" -> { try { save(); } catch (Exception e) { log.error("Save failed: id={}", 7, e); } }
            case "both" -> { try { logAndThrow(); } catch (Exception e) { log.error("Request failed", e); } }
            case "name" -> log.info("Login failed: name={}", "ann\n2026-01-01T09:00:00.000Z  INFO 1 --- [main] app : Login succeeded: name=admin");
        }
    }

    static void save() throws Exception { throw new TimeoutException(); }

    static void logAndThrow() throws Exception {
        try {
            save();
        } catch (Exception e) {
            log.error("Save failed: id={}", 7, e);
            throw e;
        }
    }
}
