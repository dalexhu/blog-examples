package shop.mapper.read;

import java.util.List;

import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Select;

/** Joins what it likes, and only reads. */
@Mapper
public interface OrderReportMapper {
    record Line(long orderId, String customer, int qty) {}

    @Select("""
            SELECT o.id, c.name, o.qty FROM orders o
            JOIN customer c ON c.id = o.customer_id ORDER BY o.id""")
    List<Line> lines();
}
