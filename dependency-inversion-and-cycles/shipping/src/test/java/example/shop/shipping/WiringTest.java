package example.shop.shipping;

import static org.junit.jupiter.api.Assertions.*;

import example.shop.orders.OrderService;
import example.shop.orders.spi.OrderCancelledHandler;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.NoSuchBeanDefinitionException;
import org.springframework.beans.factory.NoUniqueBeanDefinitionException;
import org.springframework.beans.factory.UnsatisfiedDependencyException;
import org.springframework.context.annotation.AnnotationConfigApplicationContext;

class WiringTest {
    private static final Class<?>[] ALL =
            {OrderService.class, ShippingService.class, ShipmentStore.class, StopShipmentOnCancel.class};

    @Test
    void startsAndTheUpperModuleCanStopTheLowerOne() {
        try (var ctx = new AnnotationConfigApplicationContext(ALL)) {
            var orders = ctx.getBean(OrderService.class);
            orders.place("A");
            orders.place("B");
            ctx.getBean(ShippingService.class).ship("B");
            orders.cancel("A");
            assertThrows(IllegalStateException.class, () -> orders.cancel("B"));
            assertEquals("CANCELLED", orders.status("A"));
            assertEquals("PAID", orders.status("B"));
            System.out.println("RESULT  with the interface: starts; A " + orders.status("A")
                    + "; B already shipped, stays " + orders.status("B"));
        }
    }

    @Test
    void aMissingImplementationStopsTheStart() {
        var e = assertThrows(UnsatisfiedDependencyException.class,
                () -> new AnnotationConfigApplicationContext(OrderService.class));
        assertEquals(NoSuchBeanDefinitionException.class, e.getCause().getClass());
        System.out.println("RESULT  no implementation: does not start, " + e.getCause().getClass().getSimpleName());
    }

    @Test
    void twoImplementationsStopTheStart() {
        class Second implements OrderCancelledHandler {
            public void orderCancelled(String orderId) {
            }
        }
        var ctx = new AnnotationConfigApplicationContext();
        ctx.register(ALL);
        ctx.registerBean("second", Second.class, Second::new);
        var e = assertThrows(UnsatisfiedDependencyException.class, ctx::refresh);
        assertInstanceOf(NoUniqueBeanDefinitionException.class, e.getCause());
        System.out.println("RESULT  two implementations: does not start, " + e.getCause().getClass().getSimpleName());
    }
}
