package example.events;

import org.springframework.context.event.EventListener;
import org.springframework.stereotype.Component;
import org.springframework.transaction.event.TransactionalEventListener;

/** The usual listeners, with nothing written down. */
@Component
class PlainWay {
    record PlacedA(long orderId) {}

    record PlacedB(long orderId) {}

    private final Shop.Outside outside;

    PlainWay(Shop.Outside outside) {
        this.outside = outside;
    }

    @EventListener
    void inside(PlacedA e) {
        outside.mail(String.valueOf(e.orderId()));
    }

    @TransactionalEventListener     // AFTER_COMMIT
    void afterCommit(PlacedB e) {
        outside.mail(String.valueOf(e.orderId()));
    }
}
