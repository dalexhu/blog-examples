package shop.mapper.table;

import org.apache.ibatis.annotations.Delete;
import org.apache.ibatis.annotations.Insert;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Select;

@Mapper
public interface OrderMapper {
    record Order(long id, long customerId, long itemId, int qty) {}

    @Insert("INSERT INTO orders (customer_id, item_id, qty) VALUES (#{customerId}, #{itemId}, #{qty})")
    void insert(long customerId, long itemId, int qty);

    @Select("SELECT id, customer_id, item_id, qty FROM orders ORDER BY id")
    java.util.List<Order> all();

    @Select("SELECT COUNT(*) FROM orders")
    int count();

    @Delete("DELETE FROM orders")
    void clear();
}
