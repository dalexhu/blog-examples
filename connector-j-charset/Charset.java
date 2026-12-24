import java.sql.*;

/** Writes one character at a time and reads it back. Arguments: URL parameters, table. */
public class Charset {
    public static void main(String[] args) throws Exception {
        String[][] samples = {
            {"é", "\u00e9"}, {"em dash", "\u2014"}, {"non-breaking hyphen", "\u2011"}, {"中", "\u4e2d"}, {"emoji", "\ud83d\ude00"}};
        String url = "jdbc:mysql://db:3306/demo?useSSL=false&allowPublicKeyRetrieval=true" + args[0];
        var out = new java.io.PrintStream(System.out, true, "UTF-8");
        try (Connection c = DriverManager.getConnection(url, "demo", "demo-only"); Statement s = c.createStatement()) {
            try (ResultSet r = s.executeQuery("select @@character_set_client")) {
                r.next();
                out.println("   connection charset: " + r.getString(1));
            }
            for (String[] x : samples) {
                s.executeUpdate("delete from " + args[1]);
                String result;
                try (PreparedStatement p = c.prepareStatement("insert into " + args[1] + " values (?)")) {
                    p.setString(1, x[1]);
                    p.executeUpdate();
                    try (ResultSet r = s.executeQuery("select v from " + args[1])) {
                        r.next();
                        result = x[1].equals(r.getString(1)) ? "ok" : "saved as " + r.getString(1) + "  <- lost, no error";
                    }
                } catch (SQLException e) {
                    result = "error: " + e.getMessage().replaceAll(" for column.*", "");
                }
                out.println("   " + (x[0] + "                     ").substring(0, 21) + result);
            }
        }
    }
}
