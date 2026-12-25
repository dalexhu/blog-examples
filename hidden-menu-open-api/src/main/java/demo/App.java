package demo;

import jakarta.servlet.DispatcherType;
import java.net.URI;
import java.net.http.*;
import java.util.*;
import org.springframework.boot.builder.SpringApplicationBuilder;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.context.ConfigurableApplicationContext;
import org.springframework.context.annotation.*;
import org.springframework.core.env.Environment;
import org.springframework.http.HttpMethod;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.config.Customizer;
import org.springframework.security.config.annotation.method.configuration.EnableMethodSecurity;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.userdetails.*;
import org.springframework.security.provisioning.InMemoryUserDetailsManager;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.web.servlet.mvc.method.annotation.RequestMappingHandlerMapping;

@SpringBootApplication
public class App {
    record Order(int id, String owner) {}
    static final Map<Integer, Order> ORDERS = Map.of(1, new Order(1, "ann"), 2, new Order(2, "bob"));

    @RestController
    static class Api {
        @GetMapping("/api/menu") List<String> menu(Authentication user) { return can(user, "user:delete") ? List.of("Orders", "Users") : List.of("Orders"); }
        @GetMapping("/api/orders/{id}") Order order(@PathVariable int id) { return ORDERS.get(id); }
        @GetMapping("/api/my-orders/{id}") Order myOrder(@PathVariable int id, Authentication user) {
            Order order = ORDERS.get(id);
            if (order == null || !order.owner().equals(user.getName())) throw new ResponseStatusException(org.springframework.http.HttpStatus.NOT_FOUND);
            return order;
        }
        @GetMapping("/api/users") String users() { return "all users"; }
        @DeleteMapping("/api/users/{id}") String delete(@PathVariable int id) { return "deleted " + id; }
        @PostMapping("/api/users/{id}/reset-password") String reset(@PathVariable int id) { return "reset " + id; }
        @GetMapping("/api/reports/users.csv") String export() { return "all users as CSV"; } // added last week
    }
    static boolean can(Authentication user, String permission) { return user.getAuthorities().stream().anyMatch(a -> a.getAuthority().equals(permission)); }

    @Bean UserDetailsService users() {
        return new InMemoryUserDetailsManager(
            User.withUsername("ann").password("{noop}demo").authorities("order:read").build(),
            User.withUsername("admin").password("{noop}demo").authorities("order:read", "user:read", "user:delete", "user:reset").build());
    }
    static HttpSecurity common(HttpSecurity http) throws Exception { return http.csrf(c -> c.disable()).httpBasic(Customizer.withDefaults()); }

    // 1. Everybody who is logged in may call everything. The front end hides the menu.
    @Bean @Profile("menu") SecurityFilterChain menuOnly(HttpSecurity http) throws Exception {
        return common(http).authorizeHttpRequests(a -> a.anyRequest().authenticated()).build();
    }
    // 2. Rules for what somebody thought of; the rest is open to everybody who is logged in.
    @Bean @Profile("open") SecurityFilterChain openByDefault(HttpSecurity http) throws Exception {
        return common(http).authorizeHttpRequests(a -> a
            .requestMatchers(HttpMethod.GET, "/api/users/**").hasAuthority("user:read")
            .requestMatchers(HttpMethod.DELETE, "/api/users/**").hasAuthority("user:delete")
            .anyRequest().authenticated()).build();
    }
    // 3. The same rules; the rest is closed.
    @Bean @Profile("closed | closed-errors") SecurityFilterChain closedByDefault(HttpSecurity http, Environment env) throws Exception {
        boolean showErrors = env.matchesProfiles("closed");
        return common(http).authorizeHttpRequests(a -> (showErrors ? a.dispatcherTypeMatchers(DispatcherType.ERROR).permitAll() : a)
            .requestMatchers("/api/menu").authenticated()
            .requestMatchers(HttpMethod.GET, "/api/orders/**", "/api/my-orders/**").hasAuthority("order:read")
            .requestMatchers(HttpMethod.GET, "/api/users/**").hasAuthority("user:read")
            .requestMatchers(HttpMethod.DELETE, "/api/users/**").hasAuthority("user:delete")
            .anyRequest().denyAll()).build();
    }

    static final HttpClient CLIENT = HttpClient.newHttpClient();
    static HttpResponse<String> call(ConfigurableApplicationContext app, String user, String method, String path) throws Exception {
        String port = app.getEnvironment().getProperty("local.server.port");
        return CLIENT.send(HttpRequest.newBuilder(URI.create("http://localhost:" + port + path)).method(method, HttpRequest.BodyPublishers.noBody())
            .header("Authorization", "Basic " + Base64.getEncoder().encodeToString((user + ":demo").getBytes())).build(), HttpResponse.BodyHandlers.ofString());
    }

    public static void main(String[] args) throws Exception {
        String[][] calls = {{"GET", "/api/users"}, {"DELETE", "/api/users/2"}, {"POST", "/api/users/2/reset-password"}, {"GET", "/api/reports/users.csv"}};
        Map<String, ConfigurableApplicationContext> apps = new LinkedHashMap<>();
        for (String p : List.of("menu", "open", "closed", "closed-errors")) apps.put(p, new SpringApplicationBuilder(App.class).profiles(p).run());

        System.out.println("ann's menu: " + call(apps.get("menu"), "ann", "GET", "/api/menu").body());
        System.out.println("== ann may only read orders. What does the API answer her?");
        System.out.printf("%-40s%-14s%-18s%s%n", "", "menu hidden", "rules, else open", "rules, else closed");
        for (String[] c : calls) {
            System.out.printf("%-40s", c[0] + " " + c[1]);
            System.out.printf("%-14s%-18s%s%n", call(apps.get("menu"), "ann", c[0], c[1]).statusCode(), call(apps.get("open"), "ann", c[0], c[1]).statusCode(), call(apps.get("closed"), "ann", c[0], c[1]).statusCode());
        }
        System.out.println("== the administrator, with everything closed by default");
        for (String[] c : calls) System.out.printf("%-40s%s%n", c[0] + " " + c[1], call(apps.get("closed"), "admin", c[0], c[1]).statusCode());

        System.out.println("== ann may read orders. Order 2 belongs to bob");
        for (String path : List.of("/api/orders/1", "/api/orders/2", "/api/my-orders/1", "/api/my-orders/2")) {
            var r = call(apps.get("closed"), "ann", "GET", path);
            System.out.printf("%-40s%s %s%n", "GET " + path, r.statusCode(), r.statusCode() == 200 ? r.body() : "");
        }
        System.out.println("== the same order, when the error page is closed as well");
        System.out.printf("%-40s%s%n", "GET /api/my-orders/2", call(apps.get("closed-errors"), "ann", "GET", "/api/my-orders/2").statusCode());
        System.out.println("== a test that calls every endpoint as somebody without the permission");
        Set<String> allowed = Set.of("GET /api/menu", "GET /api/orders/{id}", "GET /api/my-orders/{id}");
        for (String p : List.of("open", "closed")) {
            List<String> open = new ArrayList<>();
            int all = 0;
            for (var info : apps.get(p).getBean(RequestMappingHandlerMapping.class).getHandlerMethods().keySet())
                for (String pattern : info.getPatternValues()) for (var method : info.getMethodsCondition().getMethods()) {
                    if (!pattern.startsWith("/api/")) continue;
                    all++;
                    String name = method + " " + pattern;
                    if (call(apps.get(p), "ann", method.name(), pattern.replaceAll("\\{[^}]+}", "1")).statusCode() != 403 && !allowed.contains(name)) open.add(name);
                }
            Collections.sort(open);
            System.out.printf("%-40s%s of %s endpoints open by mistake %s%n", p.equals("open") ? "rules, else open" : "rules, else closed", open.size(), all, open.isEmpty() ? "" : open);
        }
        apps.values().forEach(ConfigurableApplicationContext::close);
    }
}
