import java.io.OutputStream;
import org.apache.poi.xssf.usermodel.XSSFWorkbook;

public class App {
    public static void main(String[] args) throws Exception {
        System.out.println("  application started");
        try {
            export();
        } catch (Throwable t) {          // only here to show what got past catch (Exception)
            System.out.println("  escaped: " + t);
        }
        where("org.apache.poi.util.XMLHelper");
        where("org.apache.poi.util.StringUtil");
    }

    static void export() {
        try (var book = new XSSFWorkbook()) {
            book.createSheet("orders").createRow(0).createCell(0).setCellValue("hello");
            book.write(OutputStream.nullOutputStream());
            System.out.println("  exported");
        } catch (Exception e) {
            System.out.println("  handled: " + e);
        }
    }

    /** The question that matters: which file did this class come from? */
    static void where(String name) throws Exception {
        var source = Class.forName(name, false, App.class.getClassLoader()).getProtectionDomain().getCodeSource();
        System.out.println("  " + name.substring(name.lastIndexOf('.') + 1) + " comes from "
                + source.getLocation().getPath().replaceAll(".*/", ""));
    }
}
