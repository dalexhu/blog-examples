import java.nio.file.*;
import java.text.SimpleDateFormat;
import java.time.OffsetDateTime;
import java.time.temporal.ChronoUnit;
import java.util.*;
import net.sf.jasperreports.engine.*;
import net.sf.jasperreports.engine.data.JRMapCollectionDataSource;

/** Fills each template with the same rows. Arguments: data file, output folder, templates. */
public class App {
    public static void main(String[] args) throws Exception {
        var rows = new ArrayList<Map<String, ?>>();
        for (var line : Files.readAllLines(Path.of(args[0])).stream().skip(1).toList()) {
            var c = line.split(",", 6);
            var row = new HashMap<String, Object>();
            row.put("sample", c[0]);
            row.put("date", new SimpleDateFormat("yyyy-MM-dd").parse(c[1]));
            row.put("weight", number(c[2]));
            row.put("purity", number(c[3]));
            row.put("result", text(c[4]));
            row.put("remark", text(c[5].replace("\"", "")));
            rows.add(row);
        }
        for (var template : Arrays.asList(args).subList(2, args.length)) {
            var parameters = new HashMap<String, Object>();
            parameters.put("generated", OffsetDateTime.now().truncatedTo(ChronoUnit.SECONDS).toString());
            var print = JasperFillManager.fillReport(
                    JasperCompileManager.compileReport(template), parameters, new JRMapCollectionDataSource(rows));
            var name = Path.of(template).getFileName().toString().replace(".jrxml", ".pdf");
            JasperExportManager.exportReportToPdfFile(print, Path.of(args[1], name).toString());
        }
    }

    static Double number(String s) { return s.isEmpty() ? null : Double.valueOf(s); }

    static String text(String s) { return s.isEmpty() ? null : s; }
}
