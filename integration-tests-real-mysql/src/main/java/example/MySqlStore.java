package example;

import java.sql.Connection;
import java.sql.SQLException;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;

public class MySqlStore implements Store {
    private final Connection db;

    public MySqlStore(Connection db) {
        this.db = db;
    }

    @Override
    public List<String> unpaidSince(LocalDateTime limit) {
        String sql = """
                SELECT o.id FROM orders o
                WHERE o.status = 'UNPAID'
                  AND o.created_at <= ?
                  AND NOT EXISTS (SELECT 1 FROM reminders r WHERE r.order_id = o.id)
                ORDER BY o.id""";
        try (var statement = db.prepareStatement(sql)) {
            statement.setObject(1, limit);
            var ids = new ArrayList<String>();
            var rows = statement.executeQuery();
            while (rows.next()) ids.add(rows.getString(1));
            return ids;
        } catch (SQLException e) {
            throw new IllegalStateException(e);
        }
    }

    @Override
    public void saveReminder(String order, LocalDateTime at) {
        try (var statement = db.prepareStatement("INSERT INTO reminders (order_id, sent_at) VALUES (?, ?)")) {
            statement.setString(1, order);
            statement.setObject(2, at);
            statement.executeUpdate();
        } catch (SQLException e) {
            throw new IllegalStateException(e);
        }
    }
}
