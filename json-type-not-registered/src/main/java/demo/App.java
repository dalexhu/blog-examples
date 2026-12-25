package demo;

import com.fasterxml.jackson.annotation.*;
import com.fasterxml.jackson.core.JsonParser;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.*;
import com.fasterxml.jackson.databind.annotation.JsonDeserialize;
import com.fasterxml.jackson.databind.json.JsonMapper;
import java.io.IOException;
import java.util.*;
import java.util.concurrent.Callable;

public class App {
    // 1. A list of types on the parent. Fax was added later, and nobody thought of the list.
    @JsonTypeInfo(use = JsonTypeInfo.Id.NAME, property = "type")
    @JsonSubTypes({@JsonSubTypes.Type(value = Mail.class, name = "mail"), @JsonSubTypes.Type(value = Sms.class, name = "sms")})
    public interface Message {}
    public record Mail(String to) implements Message {}
    public record Sms(String number) implements Message {}
    public record Fax(String number) implements Message {}

    // 2. A deserializer that looks up the class itself.
    static final Map<String, Class<? extends Shape>> FOUND = Map.of("circle", Circle.class, "square", Square.class);
    @JsonDeserialize(using = Lookup.class) public abstract static class Shape { public String type; }
    public static class Circle extends Shape { public int r; }
    @JsonDeserialize(using = JsonDeserializer.None.class) public static class Square extends Shape { public int a; }
    public static class Lookup extends JsonDeserializer<Shape> {
        @Override public Shape deserialize(JsonParser p, DeserializationContext c) throws IOException {
            ObjectMapper mapper = (ObjectMapper) p.getCodec();
            JsonNode node = mapper.readTree(p);
            return mapper.readerFor(FOUND.get(node.get("type").asText())).readValue(node);
        }
    }

    // The same, without the cast.
    @JsonDeserialize(using = LookupAgain.class) public abstract static class Animal { public String type; }
    public static class Cat extends Animal { public int lives; }
    public static class LookupAgain extends JsonDeserializer<Animal> {
        @Override public Animal deserialize(JsonParser p, DeserializationContext c) throws IOException {
            return p.getCodec().treeToValue(p.getCodec().readTree(p), Cat.class);
        }
    }

    // 3. A sealed interface: the compiler knows all the types.
    @JsonTypeInfo(use = JsonTypeInfo.Id.NAME, property = "type")
    public sealed interface Event permits Created, Paid, Cancelled {}
    @JsonTypeName("created") public record Created(int id) implements Event {}
    @JsonTypeName("paid") public record Paid(int id) implements Event {}
    @JsonTypeName("cancelled") public record Cancelled(int id) implements Event {}
    // Direct subtypes only. A sealed interface below this one would need another round.
    static Map<String, Class<?>> names(Class<?> parent) {
        Map<String, Class<?>> names = new LinkedHashMap<>();
        for (Class<?> type : parent.getPermittedSubclasses()) {
            JsonTypeName name = type.getAnnotation(JsonTypeName.class);
            if (name == null || name.value().isBlank()) throw new IllegalStateException(type.getSimpleName() + " has no name");
            Class<?> other = names.put(name.value(), type);
            if (other != null) throw new IllegalStateException("\"" + name.value() + "\" is used by " + other.getSimpleName() + " and " + type.getSimpleName());
        }
        return names;
    }
    static JsonMapper sealedMapper(Class<?> parent) {
        JsonMapper mapper = new JsonMapper();
        names(parent).values().forEach(mapper::registerSubtypes); // only after all names have been checked
        return mapper;
    }

    // Three mistakes that the compiler accepts.
    @JsonTypeInfo(use = JsonTypeInfo.Id.NAME, property = "type")
    public sealed interface Copied permits Opened, Closed {}
    @JsonTypeName("opened") public record Opened(int id) implements Copied {}
    @JsonTypeName("opened") public record Closed(int id) implements Copied {} // copied, and the name wasn't changed
    public sealed interface Blank permits NoText {}
    @JsonTypeName("") public record NoText(int id) implements Blank {}
    public sealed interface Missing permits NoName {}
    public record NoName(int id) implements Missing {}

    // 4. Unknown types get a class of their own.
    @JsonTypeInfo(use = JsonTypeInfo.Id.NAME, property = "type", defaultImpl = Unknown.class, visible = true)
    @JsonSubTypes(@JsonSubTypes.Type(value = Known.class, name = "known"))
    public interface Tolerant {}
    public record Known(int id) implements Tolerant {}
    public static class Unknown implements Tolerant {
        public String type; @JsonAnySetter public Map<String, Object> rest = new LinkedHashMap<>();
        @Override public String toString() { return "Unknown[type=" + type + ", rest=" + rest + "]"; }
    }

    public static void main(String[] args) throws Exception {
        JsonMapper json = new JsonMapper();
        System.out.println("== @JsonSubTypes, and Fax is missing from the list");
        row("write a Mail", () -> json.writeValueAsString(new Mail("ann")));
        row("write a Fax", () -> json.writeValueAsString(new Fax("555")));
        row("read what was written", () -> json.readValue(json.writeValueAsString(new Fax("555")), Message.class));
        System.out.println("== a list of messages");
        List<Message> list = List.of(new Mail("ann"), new Sms("555"));
        row("writeValueAsString(list)", () -> json.writeValueAsString(list));
        row("writerFor(List<Message>)", () -> json.writerFor(new TypeReference<List<Message>>() {}).writeValueAsString(list));
        System.out.println("== a deserializer that looks up the class");
        row("the subclass is left as it is", () -> json.readValue("{\"type\":\"circle\",\"r\":1}", Shape.class).getClass().getSimpleName());
        row("the same, without the cast", () -> json.readValue("{\"type\":\"cat\",\"lives\":9}", Animal.class).getClass().getSimpleName());
        row("the subclass has using = None", () -> json.readValue("{\"type\":\"square\",\"a\":1}", Shape.class).getClass().getSimpleName());
        System.out.println("== a sealed interface");
        String cancelled = "{\"type\":\"cancelled\",\"id\":7}";
        row("Jackson 2, nothing registered", () -> json.readValue(cancelled, Event.class));
        row("Jackson 2, registered in a loop", () -> sealedMapper(Event.class).readValue(cancelled, Event.class));
        row("Jackson 3, nothing registered", () -> new tools.jackson.databind.json.JsonMapper().readValue(cancelled, Event.class));
        row("Jackson 2, written and read again", () -> {
            JsonMapper mapper = sealedMapper(Event.class);
            for (Event e : List.of(new Created(1), new Paid(2), new Cancelled(3)))
                if (!mapper.readValue(mapper.writeValueAsString(e), Event.class).equals(e)) throw new IllegalStateException("not the same: " + e);
            return "all the same";
        });
        System.out.println("== two types with the same name: write one of each, and read them again");
        row("Jackson 2, registered unchecked", () -> {
            JsonMapper mapper = new JsonMapper();
            for (Class<?> type : Copied.class.getPermittedSubclasses()) mapper.registerSubtypes(type);
            return mapper.readValue(mapper.writeValueAsString(new Opened(1)), Copied.class) + " and " + mapper.readValue(mapper.writeValueAsString(new Closed(2)), Copied.class);
        });
        row("Jackson 3, nothing registered", () -> {
            var mapper = new tools.jackson.databind.json.JsonMapper();
            return mapper.readValue(mapper.writeValueAsString(new Opened(1)), Copied.class) + " and " + mapper.readValue(mapper.writeValueAsString(new Closed(2)), Copied.class);
        });
        System.out.println("== checking the names first");
        for (Class<?> parent : List.of(Event.class, Copied.class, Blank.class, Missing.class)) row(parent.getSimpleName(), () -> names(parent).keySet());
        System.out.println("== a type from a newer version of the other side");
        row("without a default", () -> json.readValue("{\"type\":\"pigeon\",\"to\":\"ann\"}", Message.class));
        row("with defaultImpl", () -> json.readValue("{\"type\":\"pigeon\",\"to\":\"ann\"}", Tolerant.class));
    }
    static void row(String label, Callable<Object> work) {
        String result;
        try { result = String.valueOf(work.call()); }
        catch (Throwable e) { result = e.getClass().getSimpleName() + (e.getMessage() == null ? "" : ": " + e.getMessage().lines().findFirst().orElse("").replaceAll("demo.App.", "")); }
        System.out.printf("%-34s%s%n", label, result.length() > 150 ? result.substring(0, 150) + "..." : result);
    }
}
