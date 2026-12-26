package demo;

import io.micrometer.core.instrument.MeterRegistry;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.util.*;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.EnableAutoConfiguration;
import org.springframework.context.annotation.*;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.HttpStatusCode;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.context.request.WebRequest;
import org.springframework.web.servlet.mvc.method.annotation.ResponseEntityExceptionHandler;

/** The same six mistakes, answered by two global exception handlers. */
@Configuration
@EnableAutoConfiguration
@Import({Errors.Api.class, Errors.AsWritten.class, Errors.WithStatus.class})
public class Errors {
    record Result(Object data, String code, String message) {}

    record NewItem(String name, int amount) {}

    static class NotFound extends RuntimeException {
        NotFound(String message) { super(message); }
    }

    @RestController
    static class Api {
        @GetMapping("/items")
        Result get(@RequestParam int id) {
            if (id == 7) throw new NotFound("Item 7 does not exist");
            return new Result(List.of(1).get(id), null, null);  // id 1 is a bug: index out of bounds
        }

        @PostMapping("/items")
        Result add(@RequestBody NewItem item) { return new Result(item, null, null); }
    }

    /** What many standards show: every error becomes a Result, and nobody mentions the HTTP status. */
    @Profile("as-written")
    @RestControllerAdvice
    static class AsWritten {
        @ExceptionHandler(NotFound.class)
        Result business(NotFound e) { return new Result(null, "NOT_FOUND", e.getMessage()); }

        @ExceptionHandler(Exception.class)
        Result other(Exception e) { return new Result(null, "UNKNOWN", "Unknown error"); }
    }

    /** The parent class already knows the status of every exception that Spring itself throws. */
    @Profile("with-status")
    @RestControllerAdvice
    static class WithStatus extends ResponseEntityExceptionHandler {
        @ExceptionHandler(NotFound.class)
        ResponseEntity<Result> business(NotFound e) {
            return ResponseEntity.status(404).body(new Result(null, "NOT_FOUND", e.getMessage()));
        }

        @ExceptionHandler(Exception.class)
        ResponseEntity<Result> other(Exception e) {
            return ResponseEntity.status(500).body(new Result(null, "UNKNOWN", "Unknown error"));
        }

        @Override
        protected ResponseEntity<Object> handleExceptionInternal(
                Exception e, Object body, HttpHeaders headers, HttpStatusCode status, WebRequest request) {
            var reason = HttpStatus.valueOf(status.value()).getReasonPhrase();
            return ResponseEntity.status(status).headers(headers).body(new Result(null, "REQUEST", reason));
        }
    }

    public static void main(String[] args) throws Exception {
        var client = HttpClient.newHttpClient();
        var cases = new LinkedHashMap<String, String[]>();
        cases.put("the item does not exist", new String[] {"GET", "/items?id=7", null});
        cases.put("a bug in our code", new String[] {"GET", "/items?id=1", null});
        cases.put("no such address", new String[] {"GET", "/itmes?id=1", null});
        cases.put("DELETE is not supported", new String[] {"DELETE", "/items?id=1", null});
        cases.put("id=abc", new String[] {"GET", "/items?id=abc", null});
        cases.put("the JSON is broken", new String[] {"POST", "/items", "{\"name\":"});
        for (var profile : List.of("as-written", "with-status")) {
            try (var app = SpringApplication.run(Errors.class, "--spring.profiles.active=" + profile, "--server.port=0")) {
                System.out.println("  handler: " + profile);
                var base = "http://localhost:" + app.getEnvironment().getProperty("local.server.port");
                for (var c : cases.entrySet()) {
                    var v = c.getValue();
                    var body = v[2] == null ? HttpRequest.BodyPublishers.noBody() : HttpRequest.BodyPublishers.ofString(v[2]);
                    var answer = client.send(HttpRequest.newBuilder(URI.create(base + v[1])).method(v[0], body)
                            .header("Content-Type", "application/json").build(), HttpResponse.BodyHandlers.ofString());
                    System.out.printf("    %-26s%d  %s%n", c.getKey(), answer.statusCode(), answer.body().replace("\"data\":null,", ""));
                }
                Thread.sleep(200);  // the last request is counted after its answer was sent
                var failed = app.getBean(MeterRegistry.class).find("http.server.requests").timers().stream()
                        .filter(t -> !"SUCCESS".equals(t.getId().getTag("outcome"))).mapToLong(t -> t.count()).sum();
                System.out.println("    failed requests according to the metrics: " + failed + " of " + cases.size());
            }
        }
    }
}
