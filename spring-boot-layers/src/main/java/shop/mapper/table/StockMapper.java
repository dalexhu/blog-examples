package shop.mapper.table;

import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Select;
import org.apache.ibatis.annotations.Update;

@Mapper
public interface StockMapper {
    @Update("UPDATE stock SET qty = qty - #{n} WHERE item_id = #{itemId}")
    int subtract(long itemId, int n);

    @Update("UPDATE stock SET qty = qty - #{n} WHERE item_id = #{itemId} AND qty >= #{n}")
    int subtractIfEnough(long itemId, int n);

    @Select("SELECT qty FROM stock WHERE item_id = #{itemId}")
    int left(long itemId);

    @Update("UPDATE stock SET qty = #{qty} WHERE item_id = #{itemId}")
    void set(long itemId, int qty);
}
