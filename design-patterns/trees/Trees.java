import java.util.*;
import java.util.stream.*;

/** Composite, Visitor, Iterator, Interpreter and Flyweight. */
public class Trees {
    // ---- Composite
    interface Node { String name(); long size(); }
    record Doc(String name, long size) implements Node {}
    static class Folder implements Node {
        final String name; final boolean checked;
        final List<Node> children = new ArrayList<>();
        Folder(String name, boolean checked) { this.name = name; this.checked = checked; }
        public String name() { return name; }
        public long size() { return children.stream().mapToLong(Node::size).sum(); }
        boolean contains(Node other) {
            return this == other || children.stream().anyMatch(c -> c == other || c instanceof Folder f && f.contains(other));
        }
        void add(Node n) {
            if (checked && n instanceof Folder f && f.contains(this)) throw new IllegalArgumentException(name + " is inside " + f.name);
            children.add(n);
        }
    }
    static String moveIntoItself(boolean checked) {
        Folder docs = new Folder("docs", checked), old = new Folder("old", checked);
        docs.add(new Doc("a", 10)); docs.add(old);
        try { old.add(docs); return "size " + docs.size(); }
        catch (RuntimeException | StackOverflowError e) { return e.getClass().getSimpleName() + (e.getMessage() == null ? "" : ": " + e.getMessage()); }
    }

    // ---- Interpreter and Visitor: one rule, two uses
    sealed interface Rule {}
    record Is(String field, String value) implements Rule {}
    record MoreThan(String field, int value) implements Rule {}
    record And(Rule left, Rule right) implements Rule {}
    record Or(Rule left, Rule right) implements Rule {}

    static boolean test(Rule r, Map<String, Object> row) {
        return switch (r) {
            case Is(var f, var v) -> v.equals(row.get(f));
            case MoreThan(var f, var v) -> (int) row.get(f) > v;
            case And(var a, var b) -> test(a, row) && test(b, row);
            case Or(var a, var b) -> test(a, row) || test(b, row);
        };
    }
    static final Set<String> COLUMNS = Set.of("country", "total");
    static String column(String f) { if (!COLUMNS.contains(f)) throw new IllegalArgumentException("unknown field " + f); return f; }
    static String sql(Rule r, List<Object> params, boolean brackets) {
        return switch (r) {
            case Is(var f, var v) -> { params.add(v); yield column(f) + " = ?"; }
            case MoreThan(var f, var v) -> { params.add(v); yield column(f) + " > ?"; }
            case And(var a, var b) -> join(a, " AND ", b, params, brackets);
            case Or(var a, var b) -> join(a, " OR ", b, params, brackets);
        };
    }
    static String join(Rule a, String op, Rule b, List<Object> params, boolean brackets) {
        String s = sql(a, params, brackets) + op + sql(b, params, brackets);
        return brackets ? "(" + s + ")" : s;
    }

    // ---- Iterator
    static class Server {
        final List<Integer> rows = new ArrayList<>(IntStream.rangeClosed(1, 1000).boxed().toList());
        int requests;
        List<Integer> page(int offset, int size) { requests++; return List.copyOf(rows.subList(Math.min(offset, rows.size()), Math.min(offset + size, rows.size()))); }
        List<Integer> after(int id, int size) { requests++; return rows.stream().filter(r -> r > id).limit(size).toList(); }
    }
    static Iterator<Integer> all(Server s) {
        return new Iterator<>() {
            private Iterator<Integer> page = List.<Integer>of().iterator();
            private int last = 0;
            private boolean end;
            public boolean hasNext() {
                if (!page.hasNext() && !end) { page = s.after(last, 100).iterator(); end = !page.hasNext(); }
                return page.hasNext();
            }
            public Integer next() { if (!hasNext()) throw new NoSuchElementException(); return last = page.next(); }
        };
    }

    // ---- Flyweight
    record Style(String font, int size) {}
    static class MutableStyle { String color = "black"; }

    public static void main(String[] args) {
        System.out.println("== composite");
        var root = new Folder("root", true);
        var photos = new Folder("photos", true);
        photos.add(new Doc("cat", 300)); root.add(photos); root.add(new Doc("notes", 20));
        System.out.println("size of everything: " + root.size());
        System.out.println("folder moved into its own subfolder: " + moveIntoItself(false));
        System.out.println("checked when adding:                 " + moveIntoItself(true));

        System.out.println("== one rule, two uses: (CA or US) and total > 100");
        Rule rule = new And(new Or(new Is("country", "CA"), new Is("country", "US")), new MoreThan("total", 100));
        Map<String, Object> small = Map.of("country", "CA", "total", 50);
        System.out.println("an order from CA over 50: " + test(rule, small));
        var params = new ArrayList<Object>();
        System.out.println("SQL: " + sql(rule, params, true) + " " + params);
        System.out.println("without brackets: " + sql(rule, new ArrayList<>(), false));
        System.out.println("which finds the same order: " + (small.get("country").equals("CA") || small.get("country").equals("US") && (int) small.get("total") > 100));

        System.out.println("== iterator: 1000 rows, 100 per page");
        var s = new Server();
        var it = all(s);
        while (it.next() != 42) { }
        System.out.println("requests to find row 42: " + s.requests);
        s = new Server();
        for (int offset = 0; ; offset += 100) { var p = s.page(offset, 100); if (p.isEmpty()) break; s.rows.removeAll(new HashSet<>(p)); }
        System.out.println("delete everything, by offset:  " + s.rows.size() + " rows left");
        s = new Server();
        for (var i = all(s); i.hasNext(); ) s.rows.remove(i.next());
        System.out.println("delete everything, by last id: " + s.rows.size() + " rows left");

        System.out.println("== flyweight");
        var pool = new HashMap<Style, Style>();
        Set<Style> separate = Collections.newSetFromMap(new IdentityHashMap<>()), shared = Collections.newSetFromMap(new IdentityHashMap<>());
        for (int i = 0; i < 100_000; i++) {
            var style = new Style("Arial", 10 + i % 4);
            separate.add(style);
            shared.add(pool.computeIfAbsent(style, k -> k));
        }
        System.out.println("styles for 100000 letters: " + separate.size() + " objects, shared " + shared.size());
        var common = new MutableStyle();
        MutableStyle first = common, second = common;
        first.color = "red";
        System.out.println("color of another letter after changing one: " + second.color);
        Integer a = 127, b = 127, c = 128, d = 128;
        System.out.println("127 == 127: " + (a == b) + ", 128 == 128: " + (c == d) + ", equals: " + c.equals(d));
    }
}
