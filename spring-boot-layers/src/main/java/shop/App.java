package shop;

import static com.tngtech.archunit.base.DescribedPredicate.not;
import static com.tngtech.archunit.core.domain.JavaClass.Predicates.resideInAPackage;

import java.util.List;
import java.util.function.Supplier;

import org.apache.ibatis.executor.Executor;
import org.apache.ibatis.mapping.MappedStatement;
import org.apache.ibatis.plugin.Interceptor;
import org.apache.ibatis.plugin.Intercepts;
import org.apache.ibatis.plugin.Invocation;
import org.apache.ibatis.plugin.Signature;
import org.apache.ibatis.session.ResultHandler;
import org.apache.ibatis.session.RowBounds;
import org.springframework.beans.factory.BeanCurrentlyInCreationException;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Component;

import com.tngtech.archunit.core.domain.JavaClasses;
import com.tngtech.archunit.core.importer.ClassFileImporter;

import loop.LoopApp;
import shop.controller.CheckoutController;
import shop.mapper.table.OrderMapper;
import shop.mapper.table.StockMapper;
import shop.service.composite.OrderReportService;
import shop.shortcuts.controller.TwoCallsController;
import shop.shortcuts.service.composite.GiftManagerService;

@SpringBootApplication
public class App {
    @Component
    @Intercepts(@Signature(type = Executor.class, method = "query",
            args = {MappedStatement.class, Object.class, RowBounds.class, ResultHandler.class}))
    static class Counter implements Interceptor {
        int queries;

        @Override
        public Object intercept(Invocation call) throws Throwable {
            queries++;
            return call.proceed();
        }
    }

    public static void main(String[] args) {
        try (var app = SpringApplication.run(App.class, args)) {
            var stock = app.getBean(StockMapper.class);
            var orders = app.getBean(OrderMapper.class);

            System.out.println("== 5 in stock, somebody takes 8");
            stock.set(1, 5);
            System.out.println("   through StockService:   " + result(() -> app.getBean(CheckoutController.class).post(1, 1, 8))
                    + ", stock " + stock.left(1));
            System.out.println("   straight to the mapper: " + result(() -> app.getBean(GiftManagerService.class).give(1, 8))
                    + ", stock " + stock.left(1));

            System.out.println("== 50 in stock, an order for 20 is refused after the stock was taken");
            stock.set(1, 50);
            result(() -> app.getBean(TwoCallsController.class).post(1, 1, 20));
            System.out.println("   the controller calls two services: orders " + orders.count() + ", stock " + stock.left(1));
            stock.set(1, 50);
            result(() -> app.getBean(CheckoutController.class).post(1, 1, 20));
            System.out.println("   one composite service:             orders " + orders.count() + ", stock " + stock.left(1));

            System.out.println("== a list of 100 orders with customer names");
            app.getBean(JdbcClient.class).sql("""
                    INSERT INTO orders (customer_id, item_id, qty) SELECT x, 1, 1 FROM SYSTEM_RANGE(1, 100)""").update();
            var counter = app.getBean(Counter.class);
            var report = app.getBean(OrderReportService.class);
            count(counter, "ask CustomerService for each", report::oneByOne);
            count(counter, "ask CustomerService once    ", report::inBatches);
            count(counter, "read-only mapper with a join", report::joined);
        }

        System.out.println("== two basic services that need each other");
        try (var loop = new SpringApplication(LoopApp.class).run()) {
            System.out.println("   started");
        } catch (Exception e) {
            Throwable t = e;
            while (t.getCause() != null && !(t instanceof BeanCurrentlyInCreationException)) {
                t = t.getCause();
            }
            System.out.println("   does not start: " + t.getClass().getSimpleName());
        }

        System.out.println("== the arrows as rules: violations in the shop, violations in shortcuts/");
        JavaClasses all = new ClassFileImporter().importPackages("shop");
        var good = all.that(not(resideInAPackage("shop.shortcuts..")));
        var bad = all.that(resideInAPackage("shop.shortcuts.."));
        Rules.all().forEach((name, rule) -> System.out.printf("   %-30s %d   %d%n", name,
                rule.evaluate(good).getFailureReport().getDetails().size(),
                rule.evaluate(bad).getFailureReport().getDetails().size()));
    }

    private static String result(Runnable work) {
        try {
            work.run();
            return "accepted";
        } catch (RuntimeException e) {
            return "refused (" + e.getMessage() + ")";
        }
    }

    private static void count(Counter counter, String name, Supplier<List<?>> work) {
        counter.queries = 0;
        int rows = work.get().size();
        System.out.println("   " + name + ": " + counter.queries + " queries, " + rows + " rows");
    }
}
