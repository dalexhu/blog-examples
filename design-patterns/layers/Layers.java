import java.io.IOException;
import java.lang.reflect.*;
import java.util.*;
import java.util.concurrent.atomic.AtomicInteger;

/** Decorator and Proxy: adding a layer around existing code, and what gets lost on the way. */
public class Layers {
    interface Reports {
        String read(String user, String id) throws IOException;
        String readAll(String user) throws IOException;
    }
    static class RealReports implements Reports {
        public String read(String user, String id) throws IOException {
            if (id.equals("broken")) throw new IOException("disk error");
            return "content of " + id;
        }
        public String readAll(String user) throws IOException {
            return read(user, "a") + ", " + read(user, "b");       // this.read(), not the proxy's
        }
    }

    // ---- Decorators: same interface, one job each
    record Checked(Reports next) implements Reports {
        public String read(String user, String id) throws IOException { check(user); return next.read(user, id); }
        public String readAll(String user) throws IOException { check(user); return next.readAll(user); }
        private void check(String user) { if (!user.equals("owner")) throw new SecurityException("not allowed"); }
    }
    record Cached(Reports next, Map<String, String> cache) implements Reports {
        Cached(Reports next) { this(next, new HashMap<>()); }
        public String read(String user, String id) throws IOException {
            if (!cache.containsKey(id)) cache.put(id, next.read(user, id));
            return cache.get(id);
        }
        public String readAll(String user) throws IOException { return next.readAll(user); }
    }

    // ---- Extending a class instead of wrapping it
    static class CountingSet<T> extends HashSet<T> {
        int added;
        @Override public boolean add(T t) { added++; return super.add(t); }
        @Override public boolean addAll(Collection<? extends T> c) { added += c.size(); return super.addAll(c); }
    }

    // ---- A proxy made at run time: one handler for every method
    static Reports counting(Reports target, AtomicInteger calls, boolean unwrap) {
        InvocationHandler handler = (proxy, method, args) -> {
            calls.incrementAndGet();
            try { return method.invoke(target, args); }
            catch (InvocationTargetException e) { throw unwrap ? e.getCause() : e; }
        };
        return (Reports) Proxy.newProxyInstance(Layers.class.getClassLoader(), new Class<?>[]{Reports.class}, handler);
    }

    interface Call { Object run() throws Exception; }
    static String outcome(Call c) {
        try { return String.valueOf(c.run()); }
        catch (Exception e) { return e.getClass().getSimpleName() + (e.getMessage() == null ? "" : ": " + e.getMessage()); }
    }

    public static void main(String[] args) throws Exception {
        System.out.println("== inheritance");
        var set = new CountingSet<String>();
        set.addAll(List.of("a", "b", "c"));
        System.out.println("3 elements added, counted:  " + set.added);

        System.out.println("== decorators, in two orders");
        Reports good = new Checked(new Cached(new RealReports()));
        Reports bad = new Cached(new Checked(new RealReports()));
        good.read("owner", "a");
        bad.read("owner", "a");
        System.out.println("check around cache, guest:  " + outcome(() -> good.read("guest", "a")));
        System.out.println("cache around check, guest:  " + outcome(() -> bad.read("guest", "a")));

        System.out.println("== dynamic proxy");
        var calls = new AtomicInteger();
        var proxy = counting(new RealReports(), calls, true);
        proxy.readAll("owner");
        System.out.println("readAll() calls read() twice, counted: " + calls.get());
        System.out.println("cast to the real class:     " + outcome(() -> (RealReports) proxy).replaceAll(":.*", ""));
        System.out.println("exception, unwrapped:       " + outcome(() -> proxy.read("owner", "broken")));
        System.out.println("exception, not unwrapped:   "
                + outcome(() -> counting(new RealReports(), calls, false).read("owner", "broken")));
    }
}
