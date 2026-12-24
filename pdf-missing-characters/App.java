import java.util.HashMap;
import net.sf.jasperreports.engine.*;
import net.sf.jasperreports.engine.design.*;

/** Prints one line of text to a PDF. Arguments: file, text, font name (optional). */
public class App {
    public static void main(String[] args) throws Exception {
        var design = new JasperDesign();
        design.setName("demo");
        if (args.length > 2) {
            var style = new JRDesignStyle();
            style.setName("base");
            style.setDefault(true);
            style.setFontName(args[2]);
            design.addStyle(style);
        }
        var text = new JRDesignStaticText();
        text.setWidth(500);
        text.setHeight(20);
        text.setText(args[1]);
        var band = new JRDesignBand();
        band.setHeight(20);
        band.addElement(text);
        design.setTitle(band);
        try {
            var print = JasperFillManager.fillReport(
                    JasperCompileManager.compileReport(design), new HashMap<>(), new JREmptyDataSource());
            JasperExportManager.exportReportToPdfFile(print, args[0]);
            System.out.println("  exported without an error");
        } catch (Exception e) {
            System.out.println("  failed: " + e.getMessage());
        }
    }
}
