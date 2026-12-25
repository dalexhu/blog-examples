import com.fasterxml.jackson.annotation.*;
import com.fasterxml.jackson.databind.*;
import java.io.*;
import java.net.*;
import java.nio.file.*;
import java.util.*;
import javax.tools.*;

/** Compiles two versions of the same class, writes an object with one and reads it with the other. */
public class Demo {
    static int n = 0;
    static Class<?> compile(String name, String source) throws Exception {
        Path dir = Files.createDirectories(Path.of("/tmp/v" + n++)), file = dir.resolve(name + ".java");
        Files.writeString(file, "import java.io.*; import java.util.*;\n" + source);
        if (ToolProvider.getSystemJavaCompiler().run(null, null, null, "-cp", System.getProperty("java.class.path"), "-d", dir.toString(), file.toString()) != 0) throw new IllegalStateException(source);
        return new URLClassLoader(new URL[]{dir.toUri().toURL()}, Demo.class.getClassLoader()).loadClass(name);
    }
    static byte[] write(Object o) throws Exception {
        var out = new ByteArrayOutputStream();
        try (var s = new ObjectOutputStream(out)) { s.writeObject(o); }
        return out.toByteArray();
    }
    static Object read(byte[] b, Class<?> reader) throws Exception {
        try (var s = new ObjectInputStream(new ByteArrayInputStream(b)) {
            @Override protected Class<?> resolveClass(ObjectStreamClass d) throws IOException, ClassNotFoundException {
                try { return Class.forName(d.getName(), false, reader.getClassLoader()); } catch (ClassNotFoundException e) { return super.resolveClass(d); }
            }
        }) { return s.readObject(); }
    }
    static String shortly(Throwable e) {
        String m = String.valueOf(e.getMessage()).replaceAll("stream classdesc.*", "").replaceAll("[;:] *$", "").split("\n")[0];
        return e.getClass().getSimpleName() + ": " + (m.length() > 62 ? m.substring(0, 62) + "..." : m);
    }
    static void java(String what, String before, String after) throws Exception {
        String result;
        try { result = read(write(compile("User", before).getDeclaredConstructor().newInstance()), compile("User", after)).toString(); } catch (Exception e) { result = shortly(e); }
        System.out.printf("%-44s%s%n", what, result);
    }
    static String user(String id, String fields, String show) {
        return "public class User implements Serializable { " + id + fields + " public String toString() { return " + show + "; }";
    }

    public static void main(String[] args) throws Exception {
        String uid = "private static final long serialVersionUID = 1L; ", f = "String name = \"ann\"; int age = 30;", show = "\"name=\" + name + \", age=\" + age";
        System.out.println("== Java serialization, no serialVersionUID");
        java("nothing changed", user("", f, show) + "}", user("", f, show) + "}");
        java("a field was added", user("", f, show) + "}", user("", f + " String city;", show + " + \", city=\" + city") + "}");
        java("a public method was added", user("", f, show) + "}", user("", f, show) + " public boolean adult() { return age > 17; } }");
        java("a private method was added", user("", f, show) + "}", user("", f, show) + " private void x() {} }");
        System.out.println("== with serialVersionUID = 1L");
        String old = user(uid, f, show) + "}";
        java("a field was added", old, user(uid, f + " String city = \"Calgary\";", show + " + \", city=\" + city") + "}");
        java("a field was removed", old, user(uid, "String name = \"ann\";", "\"name=\" + name") + "}");
        java("a field was renamed", old, user(uid, "String fullName; int age;", "\"fullName=\" + fullName + \", age=\" + age") + "}");
        java("int became long", old, user(uid, "String name; long age;", show) + "}");
        java("int became Integer", old, user(uid, "String name; Integer age;", show) + "}");
        java("the version is now 2L", old, user(uid.replace("1L", "2L"), f, show) + "}");
        String renamed;
        try { renamed = read(write(compile("User", old).getDeclaredConstructor().newInstance()), compile("Person", old.replace("class User", "class Person"))).toString(); } catch (Exception e) { renamed = shortly(e); }
        System.out.printf("%-44s%s%n", "the class was renamed", renamed);
        java("a field that is not Serializable", user(uid, f + " Object lock = new Object();", show) + "}", old);
        System.out.println("== a record, no serialVersionUID");
        java("a component was added", "public record User(String name, int age) implements Serializable { public User() { this(\"ann\", 30); } }",
            "public record User(String name, int age, String city) implements Serializable { public User() { this(null, 0, null); } }");

        System.out.println("== JSON with a plain ObjectMapper (Jackson 2)");
        ObjectMapper plain = new ObjectMapper(), lenient = new ObjectMapper().disable(DeserializationFeature.FAIL_ON_UNKNOWN_PROPERTIES);
        json("new code reads old data (field added)", plain, "{\"name\":\"ann\",\"age\":30}", NewUser.class);
        json("old code reads new data (field added)", plain, "{\"name\":\"ann\",\"age\":30,\"city\":\"Calgary\"}", OldUser.class);
        System.out.printf("%-44s%s%n", "the same with Jackson 3", new tools.jackson.databind.json.JsonMapper().readValue("{\"name\":\"ann\",\"age\":30,\"city\":\"Calgary\"}", OldUser.class));
        json("the same, unknown fields ignored", lenient, "{\"name\":\"ann\",\"age\":30,\"city\":\"Calgary\"}", OldUser.class);
        json("a field was renamed, unknown ignored", lenient, "{\"name\":\"ann\",\"age\":30}", Renamed.class);
        json("renamed, with @JsonAlias", lenient, "{\"name\":\"ann\",\"age\":30}", Alias.class);
        System.out.println("== fields that should not be stored");
        Secret s = new Secret();
        System.out.printf("%-44s%s%n", "JSON", plain.writeValueAsString(s));
        Secret back = (Secret) read(write(s), Secret.class);
        System.out.printf("%-44stransient=%s, @JsonIgnore=%s%n", "Java serialization", back.a, back.b);
    }
    static void json(String what, ObjectMapper m, String data, Class<?> type) {
        String r;
        try { r = m.readValue(data, type).toString(); } catch (Exception e) { r = shortly(e); }
        System.out.printf("%-44s%s%n", what, r);
    }
    public record OldUser(String name, int age) {}
    public record NewUser(String name, int age, String city) {}
    public record Renamed(String fullName, int age) {}
    public record Alias(@JsonAlias("name") String fullName, int age) {}
    public static class Secret implements Serializable {
        private static final long serialVersionUID = 1L;
        transient String a = "secret";
        @JsonIgnore String b = "secret";
        public String getA() { return a; }
        public String getB() { return b; }
    }
}
