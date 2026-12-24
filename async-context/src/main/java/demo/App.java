package demo;

import com.alibaba.ttl.TransmittableThreadLocal;
import com.alibaba.ttl.TtlRunnable;
import io.micrometer.context.ContextRegistry;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.ThreadPoolExecutor;
import java.util.stream.IntStream;
import org.springframework.core.task.TaskDecorator;
import org.springframework.core.task.support.ContextPropagatingTaskDecorator;
import org.springframework.scheduling.concurrent.ThreadPoolTaskExecutor;

/** Who does a background task think the user is? One pool thread, requests by ann and then by bob. */
public class App {
    static ThreadLocal<String> user;

    public static void main(String[] args) throws Exception {
        twoRequests("ThreadLocal", new ThreadLocal<>(), null);
        twoRequests("InheritableThreadLocal", new InheritableThreadLocal<>(), null);
        twoRequests("TaskDecorator that copies", new ThreadLocal<>(), App::copying);
        ContextRegistry.getInstance().registerThreadLocalAccessor("user", () -> user.get(), v -> user.set(v), () -> user.remove());
        twoRequests("ContextPropagatingTaskDecorator", new ThreadLocal<>(), new ContextPropagatingTaskDecorator());
        twoRequests("TransmittableThreadLocal", new TransmittableThreadLocal<>(), TtlRunnable::get);

        System.out.println("== a task without a user, right after ann's task");
        leftover("decorator without cleaning up", r -> { String u = user.get(); return () -> { if (u != null) user.set(u); r.run(); }; });
        leftover("decorator that cleans up", App::copying);

        System.out.println("== the pool is full and the request thread runs the task itself (CallerRunsPolicy)");
        callerRuns("decorator that always removes", r -> { String u = user.get(); return () -> { user.set(u); try { r.run(); } finally { user.remove(); } }; });
        callerRuns("decorator that restores", App::copying);

        System.out.println("== places a TaskDecorator does not reach");
        user = new ThreadLocal<>();
        user.set("ann");
        System.out.println("   CompletableFuture.supplyAsync(...)    " + CompletableFuture.supplyAsync(() -> user.get()).get());
        long lost = IntStream.range(0, 1000).parallel().filter(i -> { pause(1); return user.get() == null; }).count();
        System.out.println("   parallelStream()                      " + (lost == 0 ? "every element saw ann" : "some elements saw null"));
        String[] v = new String[1];
        Thread t = Thread.ofVirtual().start(() -> v[0] = user.get());
        t.join();
        System.out.println("   new virtual thread                    " + v[0]);

        System.out.println("== the context is one shared, changeable object");
        var holder = new ThreadLocal<StringBuilder>();
        holder.set(new StringBuilder("ann"));
        var shared = holder.get();
        var f = CompletableFuture.supplyAsync(() -> { pause(100); return shared.toString(); });
        shared.setLength(0); // the request ends and clears its context
        System.out.println("   background task sees                  \"" + f.get() + "\"");
        System.exit(0);
    }

    /** Copies the value, and puts back whatever the thread had before. */
    static Runnable copying(Runnable task) {
        String captured = user.get();
        return () -> {
            String before = user.get();
            set(captured);
            try { task.run(); } finally { set(before); }
        };
    }

    static void set(String v) { if (v == null) user.remove(); else user.set(v); }

    static ThreadPoolTaskExecutor pool(TaskDecorator d) {
        var p = new ThreadPoolTaskExecutor();
        p.setCorePoolSize(1);
        p.setMaxPoolSize(1);
        if (d != null) p.setTaskDecorator(d);
        p.initialize();
        return p;
    }

    static void twoRequests(String name, ThreadLocal<String> local, TaskDecorator d) throws Exception {
        user = local;
        var p = pool(d);
        String[] seen = new String[2];
        user.set("ann");
        p.submit(() -> seen[0] = user.get()).get();
        user.set("bob");
        p.submit(() -> seen[1] = user.get()).get();
        user.remove();
        p.shutdown();
        System.out.printf("%-34s ann's task sees %-5s bob's task sees %s%n", name, seen[0], seen[1]);
    }

    static void leftover(String name, TaskDecorator d) throws Exception {
        user = new ThreadLocal<>();
        var p = pool(d);
        user.set("ann");
        p.submit(() -> { }).get();
        user.remove();
        String[] seen = new String[1];
        p.submit(() -> seen[0] = user.get()).get();
        p.shutdown();
        System.out.printf("   %-37s %s%n", name, seen[0]);
    }

    static void callerRuns(String name, TaskDecorator d) {
        user = new ThreadLocal<>();
        var p = new ThreadPoolTaskExecutor();
        p.setWaitForTasksToCompleteOnShutdown(true);
        p.setCorePoolSize(1);
        p.setMaxPoolSize(1);
        p.setQueueCapacity(0);
        p.setRejectedExecutionHandler(new ThreadPoolExecutor.CallerRunsPolicy());
        p.setTaskDecorator(d);
        p.initialize();
        user.set("ann");
        p.execute(() -> pause(200));
        p.execute(() -> { });
        System.out.printf("   %-37s request continues as %s%n", name, user.get());
        p.shutdown();
    }

    static void pause(long ms) { try { Thread.sleep(ms); } catch (InterruptedException e) { throw new RuntimeException(e); } }
}
