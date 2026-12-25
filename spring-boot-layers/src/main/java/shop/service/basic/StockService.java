package shop.service.basic;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import shop.mapper.table.StockMapper;

/** The only class that writes the stock table, so the rule "never below 0" lives here once. */
@Service
public class StockService {
    private final StockMapper stock;

    StockService(StockMapper stock) {
        this.stock = stock;
    }

    @Transactional
    public void take(long itemId, int n) {
        if (n < 1) { // taking -3 would add 3, and "qty >= -3" is always true
            throw new IllegalArgumentException("at least 1");
        }
        if (stock.subtractIfEnough(itemId, n) == 0) {
            throw new IllegalStateException("not enough stock");
        }
    }
}
