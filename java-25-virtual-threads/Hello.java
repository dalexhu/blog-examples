import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.time.ZonedDateTime;
import java.time.format.DateTimeFormatter;
import java.util.stream.Collectors;
import java.util.stream.IntStream;

/** Loads a fair number of classes, then stops. Used to compare the start-up time. */
public class Hello {
    public static void main(String[] args) {
        var client = HttpClient.newHttpClient();
        var request = HttpRequest.newBuilder(URI.create("http://localhost/")).build();
        var text = IntStream.range(0, 50).mapToObj(i -> String.format("%03d", i)).collect(Collectors.joining(","));
        var day = DateTimeFormatter.ofPattern("EEEE d MMMM uuuu").format(ZonedDateTime.now());
        if (client == null || request == null || text.isEmpty() || day.isEmpty()) System.exit(1);
    }
}
