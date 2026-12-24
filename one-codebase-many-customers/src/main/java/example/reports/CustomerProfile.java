package example.reports;

import java.util.List;
import java.util.Map;
import org.springframework.boot.context.properties.ConfigurationProperties;

/** Business code asks this what the customer has, never who the customer is. */
@ConfigurationProperties("app.customer")
public record CustomerProfile(String code, String name, Map<String, Boolean> features, List<String> sections) {

    public boolean has(String feature) {
        Boolean on = features.get(feature);
        if (on == null) throw new IllegalArgumentException("feature '" + feature + "' is not in the profile of " + code);
        return on;
    }
}
