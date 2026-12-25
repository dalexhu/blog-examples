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
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Component;

import com.tngtech.archunit.core.domain.JavaClasses;
import com.tngtech.archunit.core.importer.ClassFileImporter;

import loop.LoopApp;
import shop.controller.CheckoutController;
import shop.mapper.table.OrderMapper;
import shop.mapper.table.StockMapper;
import shop.service.basic.OrderService;
import shop.service.basic.StockService;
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
            var checkout = app.getBean(CheckoutController.class);
            String refused = refused(IllegalStateException.class, () -> checkout.post(1, 1, 8));
            System.out.println("   through StockService:   " + refused + ", stock " + stock.left(1));
            check(stock.left(1) == 5 && orders.count() == 0, "a refused order changes nothing");
            app.getBean(GiftManagerService.class).give(1, 8);
            System.out.println("   straight to the mapper: accepted, stock " + stock.left(1));
            check(stock.left(1) == -3, "the mapper does not know the rule");

            System.out.println("== 50 in stock, odd quantities");
            stock.set(1, 50);
            for (int qty : new int[] {-3, 0, 11}) {
                refused = refused(IllegalArgumentException.class, () -> checkout.post(1, 1, qty));
                System.out.printf("   order %3d: %s, stock %d%n", qty, refused, stock.left(1));
                check(stock.left(1) == 50 && orders.count() == 0, "a refused order changes nothing");
            }
            // Each service and the table must refuse by itself, not only the whole checkout.
            refused(IllegalArgumentException.class, () -> app.getBean(StockService.class).take(1, -3));
            refused(IllegalArgumentException.class, () -> app.getBean(OrderService.class).create(1, 1, -3));
            refused(DataIntegrityViolationException.class, () -> orders.insert(1, 1, 0));
            refused(DataIntegrityViolationException.class, () -> orders.insert(999, 1, 1));
            check(stock.left(1) == 50 && orders.count() == 0, "a refused order changes nothing");
            checkout.post(1, 1, 1);
            checkout.post(1, 1, 10);
            System.out.println("   order 1 and 10: accepted, stock " + stock.left(1));
            check(stock.left(1) == 39 && orders.count() == 2, "1 and 10 are fine");
            orders.clear();

            System.out.println("== 50 in stock, an order for 20 is refused after the stock was taken");
            stock.set(1, 50);
            refused(IllegalArgumentException.class, () -> app.getBean(TwoCallsController.class).post(1, 1, 20));
            System.out.println("   the controller calls two services: orders " + orders.count() + ", stock " + stock.left(1));
            check(stock.left(1) == 30 && orders.count() == 0, "two transactions: the stock stays taken");
            stock.set(1, 50);
            refused(IllegalArgumentException.class, () -> checkout.post(1, 1, 20));
            System.out.println("   one composite service:             orders " + orders.count() + ", stock " + stock.left(1));

            check(stock.left(1) == 50 && orders.count() == 0, "one transaction: everything goes back");

            System.out.println("== a list of 100 orders with customer names");
            var report = app.getBean(OrderReportService.class);
            check(sameList(report) == 0, "no orders, no lines");
            orders.insert(1, 1, 2);
            orders.insert(1, 1, 3);
            orders.insert(2, 1, 4);
            check(sameList(report) == 3, "a customer with two orders");
            orders.clear();
            app.getBean(JdbcClient.class).sql("""
                    INSERT INTO orders (customer_id, item_id, qty) SELECT x, 1, 1 FROM SYSTEM_RANGE(1, 100)""").update();
            var counter = app.getBean(Counter.class);
            count(counter, "ask CustomerService for each", 101, report::oneByOne);
            count(counter, "ask CustomerService once    ", 2, report::inBatches);
            count(counter, "read-only mapper with a join", 1, report::joined);
            check(sameList(report) == 100, "100 orders");
            System.out.println("   the same lines all three ways, also for 0 orders and for 2 orders of one customer");
        }

        System.out.println("== two basic services that need each other");
        try (var loop = new SpringApplication(LoopApp.class).run()) {
            throw new AssertionError("started, but should not");
        } catch (Exception e) {
            Throwable t = e;
            while (t.getCause() != null && !(t instanceof BeanCurrentlyInCreationException)) {
                t = t.getCause();
            }
            check(t instanceof BeanCurrentlyInCreationException, "expected a circle, got " + t);
            System.out.println("   does not start: " + t.getClass().getSimpleName());
        }

        System.out.println("== the arrows as rules: violations in the shop, violations in shortcuts/");
        JavaClasses all = new ClassFileImporter().importPackages("shop");
        var good = all.that(not(resideInAPackage("shop.shortcuts..")));
        var bad = all.that(resideInAPackage("shop.shortcuts.."));
        Rules.all().forEach((name, rule) -> {
            int inShop = rule.evaluate(good).getFailureReport().getDetails().size();
            int inShortcuts = rule.evaluate(bad).getFailureReport().getDetails().size();
            System.out.printf("   %-30s %d   %d%n", name, inShop, inShortcuts);
            check(inShop == 0 && inShortcuts > 0, name + ": 0 in the shop, at least 1 in shortcuts/");
        });
        System.out.println("everything as expected");
    }

    /** Only the expected kind of refusal counts; a broken database would be something else. */
    private static String refused(Class<? extends RuntimeException> expected, Runnable work) {
        try {
            work.run();
        } catch (RuntimeException e) {
            check(e.getClass() == expected, "expected " + expected.getSimpleName() + ", got " + e);
            return "refused (" + e.getMessage() + ")";
        }
        throw new AssertionError("accepted, but should be refused");
    }

    private static int sameList(OrderReportService report) {
        var lines = report.joined();
        check(lines.equals(report.oneByOne()) && lines.equals(report.inBatches()), "three ways, one list");
        return lines.size();
    }

    private static void count(Counter counter, String name, int expected, Supplier<List<?>> work) {
        counter.queries = 0;
        int rows = work.get().size();
        System.out.println("   " + name + ": " + counter.queries + " queries, " + rows + " rows");
        check(counter.queries == expected && rows == 100, name + ": " + expected + " queries, 100 rows");
    }

    private static void check(boolean ok, String what) {
        if (!ok) {
            throw new AssertionError(what);
        }
    }
}
