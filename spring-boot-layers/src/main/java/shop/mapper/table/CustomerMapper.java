package shop.mapper.table;

import java.util.List;

import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Select;

@Mapper
public interface CustomerMapper {
    record Customer(long id, String name) {}

    @Select("SELECT id, name FROM customer WHERE id = #{id}")
    Customer find(long id);

    @Select("""
            <script>SELECT id, name FROM customer WHERE id IN
            <foreach collection="ids" item="id" open="(" separator="," close=")">#{id}</foreach></script>""")
    List<Customer> findAll(List<Long> ids);
}
