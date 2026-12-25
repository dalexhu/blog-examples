package example;

import java.nio.file.Files;
import java.nio.file.Path;
import java.sql.Connection;
import java.sql.DriverManager;
import java.util.UUID;

/** A database that belongs to this run alone. It is dropped at the end. */
record RunDatabase(Connection connection, String name) implements AutoCloseable {

    static RunDatabase create() throws Exception {
        String server = "jdbc:mysql://" + System.getenv("DB_HOST") + "/";
        // DB_NAME is only there for the demo: it makes two runs share one database.
        String name = System.getenv().getOrDefault("DB_NAME", "it_" + UUID.randomUUID().toString().substring(0, 8));
        try (var admin = DriverManager.getConnection(server, "root", "test"); var statement = admin.createStatement()) {
            statement.execute("CREATE DATABASE IF NOT EXISTS " + name);
        }
        var db = DriverManager.getConnection(server + name, "root", "test");
        try (var statement = db.createStatement()) {
            for (String sql : Files.readString(Path.of("src/test/resources/schema.sql")).split(";\\s*\n")) {
                statement.execute(sql.replace("CREATE TABLE", "CREATE TABLE IF NOT EXISTS"));
            }
        }
        return new RunDatabase(db, name);
    }

    @Override
    public void close() throws Exception {
        try (var statement = connection.createStatement()) {
            if (System.getenv("DB_NAME") == null) statement.execute("DROP DATABASE " + name);
        }
        connection.close();
    }
}
