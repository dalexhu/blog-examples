package example.reports;

import javax.sql.DataSource;
import org.flywaydb.core.Flyway;
import org.springframework.boot.autoconfigure.flyway.FlywayMigrationStrategy;
import org.springframework.boot.autoconfigure.flyway.FlywayConfigurationCustomizer;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.jdbc.core.JdbcTemplate;

@Configuration
class DatabaseSetup {

    static String[] locations(String customer) {
        return new String[] {"classpath:db/migration/common", "classpath:db/migration/customer/" + customer};
    }

    @Bean
    FlywayConfigurationCustomizer customerSeeds(CustomerProfile customer) {
        return flyway -> flyway.locations(locations(customer.code()));
    }

    /** Checked before the first migration: afterwards the wrong database has already been changed. */
    @Bean
    FlywayMigrationStrategy checkOwnerThenMigrate(CustomerProfile customer, DataSource dataSource) {
        return (Flyway flyway) -> {
            String owner = new JdbcTemplate(dataSource).queryForObject("SELECT customer FROM database_owner", String.class);
            if (!customer.code().equals(owner)) {
                throw new IllegalStateException("this database belongs to " + owner + ", the program runs for " + customer.code());
            }
            flyway.migrate();
        };
    }
}
