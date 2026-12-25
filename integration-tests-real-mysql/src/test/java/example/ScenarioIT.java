package example;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assumptions.assumeFalse;

import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;
import java.util.stream.Stream;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.DynamicTest;
import org.junit.jupiter.api.TestFactory;
import org.yaml.snakeyaml.LoaderOptions;
import org.yaml.snakeyaml.Yaml;

/** Runs every file in scenarios/: real code, real SQL, real MySQL. */
class ScenarioIT {
    static final LocalDateTime NOW = LocalDateTime.parse("2025-09-12T09:00");
    static final List<String> STATUSES = List.of("active", "pending", "characterization");
    static RunDatabase database;

    @BeforeAll
    static void open() throws Exception {
        database = RunDatabase.create();
    }

    @AfterAll
    static void close() throws Exception {
        database.close();
    }

    @TestFactory
    List<DynamicTest> scenarios() throws Exception {
        List<Path> files;
        try (Stream<Path> found = Files.list(Path.of(System.getProperty("scenarios", "src/test/resources/scenarios")))) {
            files = found.filter(f -> f.toString().endsWith(".yml")).sorted().toList();
        }
        var tests = new ArrayList<DynamicTest>();
        var counts = new TreeMap<String, Integer>();
        for (Path file : files) {
            Map<String, Object> scenario = load(file);
            String status = scenario.getOrDefault("status", "active").toString();
            if (!STATUSES.contains(status)) throw new IllegalStateException(file + ": unknown status " + status);
            if (!status.equals("active") && !scenario.containsKey("reason")) throw new IllegalStateException(file + ": no reason");
            counts.merge(status, 1, Integer::sum);
            tests.add(DynamicTest.dynamicTest(status + " " + file.getFileName(), () -> {
                assumeFalse(status.equals("pending"), () -> "pending: " + scenario.get("reason"));
                run(file, scenario);
            }));
        }
        System.out.println("scenarios: " + counts);
        if (!counts.containsKey("active")) throw new IllegalStateException("no active scenario found"); // guard
        return tests;
    }

    static Map<String, Object> load(Path file) throws Exception {
        var options = new LoaderOptions();
        options.setAllowDuplicateKeys(false); // guard
        return new Yaml(options).load(Files.readString(file));
    }

    @SuppressWarnings("unchecked")
    void run(Path file, Map<String, Object> scenario) throws Exception {
        var db = database.connection();
        try (var statement = db.createStatement()) {
            statement.execute("DELETE FROM reminders");
            statement.execute("DELETE FROM orders");
        }
        for (var order : ((Map<String, Map<String, String>>) scenario.get("given")).entrySet()) {
            try (var insert = db.prepareStatement("INSERT INTO orders VALUES (?, ?, ?)")) {
                insert.setString(1, order.getKey());
                insert.setString(2, order.getValue().get("status"));
                insert.setObject(3, at(order.getValue().get("created")));
                insert.executeUpdate();
            }
        }
        for (String time : (List<String>) scenario.get("run")) new ReminderJob(new MySqlStore(db)).run(at(time));

        var reminded = new ArrayList<String>();
        try (var statement = db.createStatement()) {
            var rows = statement.executeQuery("SELECT order_id FROM reminders ORDER BY id");
            while (rows.next()) reminded.add(rows.getString(1));
        }
        assertEquals(((Map<String, Object>) scenario.get("then")).get("reminders"), reminded,
                file.getFileName() + ": " + scenario.get("name"));
    }

    /** "now", "now-3d" or "now-71h" */
    static LocalDateTime at(String text) {
        if (text.equals("now")) return NOW;
        return NOW.plus(Duration.parse(text.endsWith("d")
                ? "P" + text.substring(3).toUpperCase()
                : "PT" + text.substring(3).toUpperCase()));
    }
}
