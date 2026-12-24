package example.reports;

import org.springframework.boot.CommandLineRunner;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.boot.context.properties.ConfigurationPropertiesScan;
import org.springframework.context.annotation.Bean;
import org.springframework.jdbc.core.JdbcTemplate;

@SpringBootApplication
@ConfigurationPropertiesScan
public class ReportsApplication {
    public static void main(String[] args) {
        SpringApplication.run(ReportsApplication.class, args);
    }

    @Bean
    CommandLineRunner show(CustomerProfile customer, CustomerStrategies strategies, Templates templates, JdbcTemplate db) {
        return args -> {
            var menu = db.query("SELECT title, feature FROM menu ORDER BY id", (row, n) -> {
                String feature = row.getString("feature");
                return feature == null || customer.has(feature) ? row.getString("title") : null;
            }).stream().filter(t -> t != null).toList();
            System.out.println("template   " + templates.read("report.txt").lines().findFirst().orElseThrow()
                    .replace("{name}", customer.name()));
            System.out.println("sections   " + customer.sections());
            System.out.println("menu       " + menu);
            System.out.println("copied     " + strategies.pick(CopyRule.class).parts(customer.sections()));
        };
    }
}
