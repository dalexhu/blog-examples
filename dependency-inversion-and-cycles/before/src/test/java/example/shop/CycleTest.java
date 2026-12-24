package example.shop;

import static com.tngtech.archunit.library.dependencies.SlicesRuleDefinition.slices;
import static org.junit.jupiter.api.Assertions.*;

import com.tngtech.archunit.core.importer.ClassFileImporter;
import example.shop.lazy.*;
import example.shop.orders.OrderService;
import example.shop.shipping.ShippingService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.BeanCurrentlyInCreationException;
import org.springframework.context.annotation.AnnotationConfigApplicationContext;

class CycleTest {
    @Test
    void springCannotCreateTheTwoServices() {
        var e = assertThrows(Exception.class,
                () -> new AnnotationConfigApplicationContext(OrderService.class, ShippingService.class));
        Throwable cause = e;
        while (cause.getCause() != null) cause = cause.getCause();
        assertInstanceOf(BeanCurrentlyInCreationException.class, cause);
        System.out.println("RESULT  constructor cycle: does not start, " + cause.getClass().getSimpleName());
    }

    @Test
    void lazyHidesTheCycleFromSpring() {
        try (var ctx = new AnnotationConfigApplicationContext(LazyOrderService.class, LazyShippingService.class)) {
            assertNotNull(ctx.getBean(LazyOrderService.class));
            System.out.println("RESULT  same cycle with @Lazy: starts");
        }
    }

    @Test
    void archUnitStillSeesThePackageCycle() {
        var classes = new ClassFileImporter().importPackages("example.shop.orders", "example.shop.shipping");
        var result = slices().matching("example.shop.(*)..").should().beFreeOfCycles().evaluate(classes);
        assertTrue(result.hasViolation());
        System.out.println("RESULT  ArchUnit: " + result.getFailureReport().getDetails().get(0).lines()
                .limit(3).map(String::trim).reduce((a, b) -> a + " " + b).orElseThrow());
    }
}
