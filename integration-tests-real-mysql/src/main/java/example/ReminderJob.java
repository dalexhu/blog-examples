package example;

import java.time.LocalDateTime;

/** An order that is still unpaid after three days gets one reminder. */
public class ReminderJob {
    private final Store store;

    public ReminderJob(Store store) {
        this.store = store;
    }

    public int run(LocalDateTime now) {
        var orders = store.unpaidSince(now.minusDays(3));
        orders.forEach(order -> store.saveReminder(order, now));
        return orders.size();
    }
}
