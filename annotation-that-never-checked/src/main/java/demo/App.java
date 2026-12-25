package demo;

import jakarta.validation.*;
import jakarta.validation.constraints.*;
import java.net.URI;
import java.net.http.*;
import java.util.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.boot.builder.SpringApplicationBuilder;
import org.springframework.stereotype.Service;
import org.springframework.validation.annotation.Validated;
import org.springframework.web.bind.annotation.*;

@SpringBootApplication
public class App {
    interface Create {}
    record Item(@NotBlank String sku, @Min(1) int quantity) {}
    record Customer(@NotBlank String name) {}
    record Nested(@NotBlank String name, Item item) {}
    record NestedValid(@NotBlank String name, @Valid Item item) {}
    record NestedList(@NotBlank String name, List<@Valid Item> items) {}
    record Grouped(@NotBlank String name, @NotBlank(groups = Create.class) String type) {}

    @RestController
    static class Api {
        @Autowired Orders orders;
        @PostMapping("/none") String none(@RequestBody Customer c) { return "saved"; }
        @PostMapping("/valid") String valid(@Valid @RequestBody Customer c) { return "saved"; }
        @PostMapping("/nested") String nested(@Valid @RequestBody Nested c) { return "saved"; }
        @PostMapping("/nested-valid") String nestedValid(@Valid @RequestBody NestedValid c) { return "saved"; }
        @PostMapping("/nested-list") String nestedList(@Valid @RequestBody NestedList c) { return "saved"; }
        @PostMapping("/list") String list(@Valid @RequestBody List<Customer> c) { return "saved"; }
        @PostMapping("/list-inside") String listInside(@RequestBody List<@Valid Customer> c) { return "saved"; }
        @PostMapping("/group") String group(@Validated(Create.class) @RequestBody Grouped c) { return "saved"; }
        @PostMapping("/group-default") String groupDefault(@Validated({Create.class, jakarta.validation.groups.Default.class}) @RequestBody Grouped c) { return "saved"; }
        @GetMapping("/param") String param(@RequestParam @Min(1) int page) { return "saved"; }
        @PostMapping("/service") String service(@RequestBody Customer c) { return orders.save(c); }
        @PostMapping("/service-self") String self(@RequestBody Customer c) { return orders.importOne(c); }
    }

    @RestController @Validated
    static class OldStyle {
        @GetMapping("/param-class") String param(@RequestParam @Min(1) int page) { return "saved"; }
    }

    @RestController @Validated
    static class OldStyleHandled {
        @GetMapping("/param-class-handled") String param(@RequestParam @Min(1) int page) { return "saved"; }
        @ExceptionHandler(ConstraintViolationException.class) @ResponseStatus(org.springframework.http.HttpStatus.BAD_REQUEST) String bad() { return "bad"; }
    }

    @Service @Validated
    static class Orders {
        public String save(@Valid Customer c) { return "saved"; }
        public String importOne(Customer c) { return save(c); }
    }

    static final HttpClient CLIENT = HttpClient.newHttpClient();
    static String port;
    static void call(String what, String path, String body) throws Exception {
        var b = HttpRequest.newBuilder(URI.create("http://localhost:" + port + path));
        if (body == null) b.GET(); else b.header("Content-Type", "application/json").POST(HttpRequest.BodyPublishers.ofString(body));
        int s = CLIENT.send(b.build(), HttpResponse.BodyHandlers.ofString()).statusCode();
        System.out.printf("%-52s%s%n", what, s == 200 ? "200 saved" : s);
    }

    record Text(@NotNull String notNull, @NotEmpty String notEmpty, @NotBlank String notBlank, @Size(min = 2) String size, @Pattern(regexp = "[a-z]+") String pattern, @Email String email) {}
    record Primitive(@NotNull int quantity) {}
    record Boxed(@NotNull Integer quantity) {}

    public static void main(String[] args) throws Exception {
        var app = new SpringApplicationBuilder(App.class).run();
        port = app.getEnvironment().getProperty("local.server.port");
        String blank = "{\"name\":\" \"}", badItem = "{\"name\":\"ann\",\"item\":{\"sku\":\"\",\"quantity\":0}}";
        System.out.println("== a request that should be refused");
        call("no @Valid on the parameter", "/none", blank);
        call("@Valid on the parameter", "/valid", blank);
        call("bad object inside, field without @Valid", "/nested", badItem);
        call("bad object inside, field with @Valid", "/nested-valid", badItem);
        call("bad object in a list, List<@Valid Item>", "/nested-list", "{\"name\":\"ann\",\"items\":[{\"sku\":\"\",\"quantity\":0}]}");
        call("the object inside is missing, field with @Valid", "/nested-valid", "{\"name\":\"ann\"}");
        call("the body is a list, @Valid List<Customer>", "/list", "[" + blank + "]");
        call("the body is a list, List<@Valid Customer>", "/list-inside", "[" + blank + "]");
        call("@Validated(Create), blank name without a group", "/group", "{\"name\":\"\",\"type\":\"a\"}");
        call("@Validated(Create, Default), the same", "/group-default", "{\"name\":\"\",\"type\":\"a\"}");
        call("?page=0 with @Min(1), nothing on the class", "/param?page=0", null);
        call("?page=0 with @Min(1), @Validated on the class", "/param-class?page=0", null);
        call("the same, the exception is handled", "/param-class-handled?page=0", null);
        call("service with @Validated, called from outside", "/service", blank);
        call("service with @Validated, called by itself", "/service-self", blank);

        Validator v = app.getBean(Validator.class);
        System.out.println("== which values pass?");
        System.out.printf("%-12s%-10s%-10s%-10s%-14s%-18s%s%n", "", "NotNull", "NotEmpty", "NotBlank", "Size(min=2)", "Pattern([a-z]+)", "Email");
        for (String s : Arrays.asList(null, "", "  ", "a@b")) {
            Set<String> bad = new HashSet<>();
            v.validate(new Text(s, s, s, s, s, s)).forEach(x -> bad.add(x.getPropertyPath().toString()));
            String[] cols = {"notNull", "notEmpty", "notBlank", "size", "pattern", "email"};
            Object[] r = new Object[7];
            r[0] = s == null ? "null" : "\"" + s + "\"";
            for (int i = 0; i < 6; i++) r[i + 1] = bad.contains(cols[i]) ? "refused" : "passes";
            System.out.printf("%-12s%-10s%-10s%-10s%-14s%-18s%s%n", r);
        }
        System.out.println("== quantity is missing in the JSON (plain Jackson)");
        var lenient = tools.jackson.databind.json.JsonMapper.builder().disable(tools.jackson.databind.DeserializationFeature.FAIL_ON_NULL_FOR_PRIMITIVES).build();
        System.out.printf("%-52s%s%n", "@NotNull int", outcome(v, () -> lenient.readValue("{}", Primitive.class)));
        System.out.printf("%-52s%s%n", "@NotNull int, Jackson 3 as it comes", outcome(v, () -> new tools.jackson.databind.json.JsonMapper().readValue("{}", Primitive.class)));
        System.out.printf("%-52s%s%n", "@NotNull Integer", outcome(v, () -> lenient.readValue("{}", Boxed.class)));
        app.close();
    }
    static String outcome(Validator v, java.util.concurrent.Callable<Object> read) {
        try {
            Object o = read.call();
            return o + (v.validate(o).isEmpty() ? " passes" : " refused");
        } catch (Exception e) { return e.getClass().getSimpleName(); }
    }
}
