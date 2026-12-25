package shop.shortcuts.service.basic;

import shop.mapper.table.OrderMapper;
import shop.service.composite.CheckoutManagerService;

public class StockService {
    OrderMapper orders;              // basic -> another table's mapper
    CheckoutManagerService checkout; // basic -> composite
}
