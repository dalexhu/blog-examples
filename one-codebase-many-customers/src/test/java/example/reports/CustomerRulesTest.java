package example.reports;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.TreeSet;
import java.util.regex.Pattern;
import java.util.stream.Stream;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.Test;
import org.springframework.boot.env.YamlPropertySourceLoader;
import org.springframework.core.env.EnumerablePropertySource;
import org.springframework.core.io.FileSystemResource;

class CustomerRulesTest {
    private static final Path MAIN = Path.of("src/main");
    private static final Path PROFILES = MAIN.resolve("resources/customer");

    static List<String> customers() throws Exception {
        try (Stream<Path> files = Files.list(PROFILES)) {
            return files.map(f -> f.getFileName().toString()).filter(n -> n.endsWith(".yml"))
                    .map(n -> n.replace(".yml", "")).sorted().toList();
        }
    }

    /** Differences belong in the profile, or in a class marked @ForCustomer. */
    @Test
    void noCustomerNamesInBusinessCode() throws Exception {
        Pattern name = Pattern.compile("\"(" + String.join("|", customers()) + ")\"", Pattern.CASE_INSENSITIVE);
        List<String> found = new ArrayList<>();
        try (Stream<Path> files = Files.walk(MAIN.resolve("java"))) {
            for (Path file : files.filter(f -> f.toString().endsWith(".java")).toList()) {
                for (String line : Files.readAllLines(file)) {
                    if (name.matcher(line).find() && !line.contains("@ForCustomer(")) {
                        found.add(file.getFileName() + ": " + line.trim());
                    }
                }
            }
        }
        assertTrue(found.isEmpty(), "customer name in business code: " + found);
    }

    /** A feature somebody forgot must not quietly be off. */
    @Test
    void everyProfileAnswersForEveryFeature() throws Exception {
        Map<String, TreeSet<String>> features = new HashMap<>();
        for (String customer : customers()) {
            var source = (EnumerablePropertySource<?>) new YamlPropertySourceLoader()
                    .load(customer, new FileSystemResource(PROFILES.resolve(customer + ".yml"))).get(0);
            var keys = new TreeSet<String>();
            for (String key : source.getPropertyNames()) if (key.contains(".features.")) keys.add(key);
            features.put(customer, keys);
        }
        assertEquals(1, new TreeSet<>(features.values().stream().map(Object::toString).toList()).size(),
                "profiles list different features: " + features);
    }

    /** Customer folders hold data. The structure is the same for everybody. */
    @Test
    void customerMigrationsDoNotChangeTheStructure() throws Exception {
        try (Stream<Path> files = Files.walk(MAIN.resolve("resources/db/migration/customer"))) {
            for (Path file : files.filter(Files::isRegularFile).toList()) {
                assertTrue(!Pattern.compile("(?i)\\b(create|alter|drop|truncate|rename)\\b").matcher(Files.readString(file)).find(),
                        file.getFileName() + " changes the structure");
            }
        }
    }

    @Test
    void migrationsRunForEveryCustomer() throws Exception {
        for (String customer : customers()) {
            int applied = Flyway.configure().dataSource("jdbc:h2:mem:" + customer + ";DB_CLOSE_DELAY=-1", "sa", "")
                    .locations(DatabaseSetup.locations(customer)).load().migrate().migrationsExecuted;
            assertEquals(2, applied, customer);
        }
    }
}
