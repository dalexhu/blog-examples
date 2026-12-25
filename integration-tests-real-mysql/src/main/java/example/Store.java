package example;

import java.time.LocalDateTime;
import java.util.List;

/** What the reminder job needs from the database. */
public interface Store {
    List<String> unpaidSince(LocalDateTime limit);

    void saveReminder(String order, LocalDateTime at);
}
