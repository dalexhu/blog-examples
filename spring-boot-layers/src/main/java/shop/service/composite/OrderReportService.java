package shop.service.composite;

import java.util.List;
import java.util.stream.Collectors;

import org.springframework.stereotype.Service;

import shop.mapper.read.OrderReportMapper;
import shop.mapper.read.OrderReportMapper.Line;
import shop.mapper.table.CustomerMapper.Customer;
import shop.mapper.table.OrderMapper.Order;
import shop.service.basic.CustomerService;
import shop.service.basic.OrderService;

/** The same list, three ways. */
@Service
public class OrderReportService {
    private final OrderService orders;
    private final CustomerService customers;
    private final OrderReportMapper report;

    OrderReportService(OrderService orders, CustomerService customers, OrderReportMapper report) {
        this.orders = orders;
        this.customers = customers;
        this.report = report;
    }

    public List<Line> oneByOne() {
        return orders.all().stream()
                .map(o -> new Line(o.id(), customers.find(o.customerId()).name(), o.qty())).toList();
    }

    public List<Line> inBatches() {
        List<Order> all = orders.all();
        var names = customers.findAll(all.stream().map(Order::customerId).distinct().toList())
                .stream().collect(Collectors.toMap(Customer::id, Customer::name));
        return all.stream().map(o -> new Line(o.id(), names.get(o.customerId()), o.qty())).toList();
    }

    public List<Line> joined() {
        return report.lines();
    }
}
