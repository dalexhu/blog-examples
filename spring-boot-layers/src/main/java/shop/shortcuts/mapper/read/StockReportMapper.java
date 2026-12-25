package shop.shortcuts.mapper.read;

import org.apache.ibatis.annotations.Update;

public interface StockReportMapper {
    @Update("UPDATE stock SET qty = 0") // a read mapper that writes
    void reset();
}
