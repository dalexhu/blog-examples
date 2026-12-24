package example.reports;

import java.util.List;
import org.springframework.stereotype.Component;

/** Which parts of yesterday's report are copied into today's. */
public interface CopyRule {
    List<String> parts(List<String> sections);

    @Component
    class CopyEverything implements CopyRule {
        public List<String> parts(List<String> sections) {
            return sections;
        }
    }

    /** Safety must be filled in again every day. */
    @Component
    @ForCustomer("globex")
    class CopyWithoutSafety implements CopyRule {
        public List<String> parts(List<String> sections) {
            return sections.stream().filter(s -> !s.equals("safety")).toList();
        }
    }
}
