package example.shop.shipping;

/** Reads the table of orders in SQL. To Java this is only text. */
public class UsesTheSql {
    public String sql() { return "SELECT * FROM orders WHERE id = ?"; }
}
