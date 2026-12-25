package loop;

import org.springframework.context.annotation.Import;

/** Two basic services that call each other. Outside "shop", so the shop does not pick them up. */
@Import({LoopApp.InvoiceService.class, LoopApp.PaymentService.class})
public class LoopApp {
    static class InvoiceService {
        InvoiceService(PaymentService payments) {}
    }

    static class PaymentService {
        PaymentService(InvoiceService invoices) {}
    }
}
