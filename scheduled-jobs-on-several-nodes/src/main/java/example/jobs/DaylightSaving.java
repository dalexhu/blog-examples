package example.jobs;

import java.time.LocalDate;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.ArrayList;
import java.util.Date;
import java.util.List;
import java.util.TimeZone;
import org.springframework.scheduling.support.CronExpression;

/** Asks both cron parsers when they would fire around the two clock changes of 2027 in New York. */
class DaylightSaving {

    private static final ZoneId ZONE = ZoneId.of("America/New_York");

    static void print() throws Exception {
        show("clocks go forward, 02:30 does not exist", LocalDate.of(2027, 3, 14), "0 30 2 * * ?");
        show("clocks go back, 01:30 happens twice", LocalDate.of(2027, 11, 7), "0 30 1 * * ?");
        show("clocks go back, every 30 minutes from 1 to 2", LocalDate.of(2027, 11, 7), "0 0/30 1 * * ?");
    }

    private static void show(String title, LocalDate day, String cron) throws Exception {
        ZonedDateTime from = day.atStartOfDay(ZONE);
        ZonedDateTime to = from.plusDays(1);

        List<String> spring = new ArrayList<>();
        CronExpression s = CronExpression.parse(cron);
        for (ZonedDateTime t = s.next(from); t != null && t.isBefore(to); t = s.next(t)) {
            spring.add(text(t));
        }

        List<String> quartz = new ArrayList<>();
        org.quartz.CronExpression q = new org.quartz.CronExpression(cron);
        q.setTimeZone(TimeZone.getTimeZone(ZONE));
        for (Date t = q.getNextValidTimeAfter(Date.from(from.toInstant()));
                t != null && t.toInstant().isBefore(to.toInstant()); t = q.getNextValidTimeAfter(t)) {
            quartz.add(text(t.toInstant().atZone(ZONE)));
        }

        System.out.println(title + "  [" + cron + "]");
        System.out.println("  Spring: " + (spring.isEmpty() ? "does not run" : String.join(", ", spring)));
        System.out.println("  Quartz: " + (quartz.isEmpty() ? "does not run" : String.join(", ", quartz)));
    }

    private static String text(ZonedDateTime t) {
        return t.toLocalTime() + t.getOffset().toString();
    }
}
