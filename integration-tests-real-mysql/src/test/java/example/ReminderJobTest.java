package example;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import java.time.LocalDateTime;
import java.util.List;
import org.junit.jupiter.api.Test;

/** The unit test: the database is a mock. */
class ReminderJobTest {
    @Test
    void remindsEveryOrderTheStoreReturns() {
        var now = LocalDateTime.parse("2025-09-12T09:00");
        var store = mock(Store.class);
        when(store.unpaidSince(now.minusDays(3))).thenReturn(List.of("A-1"));
        assertEquals(1, new ReminderJob(store).run(now));
        verify(store).saveReminder("A-1", now);
    }
}
