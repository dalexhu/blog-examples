package example.shop.orders;

public class OrderService {
    public String find(String id) { return new OrderTable().find(id); }
}
