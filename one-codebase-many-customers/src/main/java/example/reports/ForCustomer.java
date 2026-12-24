package example.reports;

import java.lang.annotation.Retention;
import java.lang.annotation.RetentionPolicy;

/** This class replaces the default one for a customer. */
@Retention(RetentionPolicy.RUNTIME)
public @interface ForCustomer {
    String value();
}
