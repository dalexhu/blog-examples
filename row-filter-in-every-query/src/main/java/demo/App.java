package demo;

import com.baomidou.mybatisplus.annotation.*;
import com.baomidou.mybatisplus.core.*;
import com.baomidou.mybatisplus.core.conditions.query.QueryWrapper;
import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.baomidou.mybatisplus.extension.plugins.MybatisPlusInterceptor;
import com.baomidou.mybatisplus.extension.plugins.handler.MultiDataPermissionHandler;
import com.baomidou.mybatisplus.extension.plugins.inner.DataPermissionInterceptor;
import java.util.*;
import java.util.stream.Collectors;
import net.sf.jsqlparser.expression.Expression;
import net.sf.jsqlparser.expression.operators.conditional.AndExpression;
import net.sf.jsqlparser.parser.CCJSqlParserUtil;
import net.sf.jsqlparser.schema.Table;
import net.sf.jsqlparser.statement.select.PlainSelect;
import org.apache.ibatis.annotations.*;
import org.apache.ibatis.mapping.Environment;
import org.apache.ibatis.session.*;
import org.apache.ibatis.transaction.jdbc.JdbcTransactionFactory;
import org.h2.jdbcx.JdbcDataSource;

public class App {
    @TableName("orders") public static class Order { public Integer id; public Integer dept; public String status; }

    public interface Orders extends BaseMapper<Order> {
        @Select("SELECT * FROM orders WHERE status = 'new' OR status = 'paid'") List<Order> either();
        @Select("SELECT o.* FROM customers c JOIN orders o ON o.customer_id = c.id") List<Order> join();
        @Select("SELECT c.id, (SELECT COUNT(*) FROM orders o WHERE o.customer_id = c.id) AS n FROM customers c") List<Map<String, Object>> countPerCustomer();
        @Select("SELECT * FROM orders WHERE id < 3 UNION SELECT * FROM orders WHERE id >= 3") List<Order> union();
        @Select("SELECT * FROM order_view") List<Order> view();
        @Select("SELECT id, status FROM archived_orders") List<Order> archive();
        @InterceptorIgnore(dataPermission = "true") @Select("SELECT * FROM orders") List<Order> ignored();
        @Update("UPDATE orders SET status = 'x' WHERE id = 4") int updateOther();
        @Delete("DELETE FROM orders WHERE id = 4") int deleteOther();
        @Update("UPDATE orders SET status = #{status} WHERE id = #{id}") int updateStatus(Order form);
        @Insert("INSERT INTO orders VALUES (9, 20, 'new', 1)") int insertOther();
    }

    static Integer dept; // the department of the current user; a real application keeps it per request

    public static void main(String[] args) throws Exception {
        JdbcDataSource db = new JdbcDataSource();
        db.setURL("jdbc:h2:mem:shop;DB_CLOSE_DELAY=-1");
        try (var c = db.getConnection(); var s = c.createStatement()) {
            s.execute("CREATE TABLE customers (id INT PRIMARY KEY); INSERT INTO customers VALUES (1)");
            s.execute("CREATE TABLE orders (id INT PRIMARY KEY, dept INT, status VARCHAR(9), customer_id INT)");
            s.execute("INSERT INTO orders VALUES (1, 10, 'new', 1), (2, 10, 'paid', 1), (3, 20, 'new', 1), (4, 20, 'paid', 1)");
            s.execute("CREATE VIEW order_view AS SELECT * FROM orders; CREATE TABLE archived_orders AS SELECT * FROM orders");
        }
        MybatisPlusInterceptor plugins = new MybatisPlusInterceptor();
        plugins.addInnerInterceptor(new DataPermissionInterceptor(new MultiDataPermissionHandler() {
            @Override public Expression getSqlSegment(Table table, Expression where, String statement) {
                if (!table.getName().equalsIgnoreCase("orders") || dept == null) return null; // no user: no condition
                String name = table.getAlias() == null ? table.getName() : table.getAlias().getName();
                try { return CCJSqlParserUtil.parseCondExpression(name + ".dept = " + dept); } catch (Exception e) { throw new IllegalStateException(e); }
            }
        }));
        MybatisConfiguration config = new MybatisConfiguration(new Environment("demo", new JdbcTransactionFactory(), db));
        config.addInterceptor(plugins);
        config.addMapper(Orders.class);
        SqlSessionFactory factory = new MybatisSqlSessionFactoryBuilder().build(config);

        dept = 10;
        System.out.println("The user belongs to department 10, which has the orders 1 and 2.");
        System.out.println("== reading");
        try (SqlSession session = factory.openSession()) {
            Orders orders = session.getMapper(Orders.class);
            row("selectList()", ids(orders.selectList(null)));
            row("selectById(3)", orders.selectById(3) == null ? "nothing" : "order 3");
            row("WHERE status = 'new' OR status = 'paid'", ids(orders.either()));
            row("customers JOIN orders", ids(orders.join()));
            row("UNION", ids(orders.union()));
            row("subquery in the SELECT list", "count " + orders.countPerCustomer().get(0).get("N"));
            row("a view of the table", ids(orders.view()));
            row("a copy of the table", ids(orders.archive()));
            row("a mapper method with @InterceptorIgnore", ids(orders.ignored()));
            try (var s = session.getConnection().createStatement(); var r = s.executeQuery("SELECT id FROM orders ORDER BY id")) {
                List<Integer> found = new ArrayList<>(); while (r.next()) found.add(r.getInt(1));
                row("plain JDBC on the same connection", found.toString());
            }
        }
        System.out.println("== writing: order 4 belongs to department 20");
        try (SqlSession session = factory.openSession()) { row("UPDATE", session.getMapper(Orders.class).updateOther() + " rows"); }
        try (SqlSession session = factory.openSession()) { row("DELETE", session.getMapper(Orders.class).deleteOther() + " rows"); }
        try (SqlSession session = factory.openSession()) { row("INSERT for department 20", session.getMapper(Orders.class).insertOther() + " rows"); }
        System.out.println("== a form for order 1, in department 10, sends dept = 20 as well");
        Order form = new Order(); form.id = 1; form.dept = 20; form.status = "paid";
        for (boolean everything : new boolean[] {true, false}) try (SqlSession session = factory.openSession()) {
            Orders orders = session.getMapper(Orders.class);
            int rows = everything ? orders.updateById(form) : orders.updateStatus(form);
            try (var s = session.getConnection().createStatement(); var r = s.executeQuery("SELECT dept FROM orders WHERE id = 1")) {
                r.next();
                row(everything ? "UPDATE with all fields of the form" : "UPDATE with the status only", rows + " rows, order 1 is now in department " + r.getInt(1));
            }
        } // not committed
        System.out.println("== a background job, where there is no user");
        dept = null;
        try (SqlSession session = factory.openSession()) { row("selectList()", ids(session.getMapper(Orders.class).selectList(null))); }

        System.out.println("== adding the condition yourself");
        String sql = "SELECT id FROM orders WHERE status = 'new' OR status = 'paid'";
        for (boolean parentheses : new boolean[] {false, true}) {
            PlainSelect select = (PlainSelect) CCJSqlParserUtil.parse(sql);
            Expression mine = CCJSqlParserUtil.parseCondExpression("dept = 10");
            Expression old = parentheses ? CCJSqlParserUtil.parseCondExpression("(" + select.getWhere() + ")") : select.getWhere();
            select.setWhere(new AndExpression(old, mine));
            System.out.println(select);
            try (var c = db.getConnection(); var s = c.createStatement(); var r = s.executeQuery(select + " ORDER BY id")) {
                List<Integer> found = new ArrayList<>(); while (r.next()) found.add(r.getInt(1));
                row("", found.toString());
            }
        }
    }
    static String ids(List<Order> list) { return list.stream().map(o -> o.id).sorted().collect(Collectors.toList()).toString(); }
    static void row(String label, String value) { System.out.printf("%-42s%s%n", label, value); }
}
