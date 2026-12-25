package shop.service.basic;

import java.util.List;

import org.springframework.stereotype.Service;

import shop.mapper.table.CustomerMapper;
import shop.mapper.table.CustomerMapper.Customer;

@Service
public class CustomerService {
    private final CustomerMapper customers;

    CustomerService(CustomerMapper customers) {
        this.customers = customers;
    }

    public Customer find(long id) {
        return customers.find(id);
    }

    public List<Customer> findAll(List<Long> ids) {
        return ids.isEmpty() ? List.of() : customers.findAll(ids); // "IN ()" is not valid SQL
    }
}
