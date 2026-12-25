package shop.shortcuts.service.composite;

import org.springframework.stereotype.Service;

import shop.mapper.table.StockMapper;

/** Writes the stock table past StockService. */
@Service
public class GiftManagerService {
    private final StockMapper stock; // composite -> table mapper

    GiftManagerService(StockMapper stock) {
        this.stock = stock;
    }

    public void give(long itemId, int qty) {
        stock.subtract(itemId, qty);
    }
}
