package example.shop;

import com.tngtech.archunit.core.domain.JavaClasses;
import com.tngtech.archunit.core.importer.ClassFileImporter;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import javax.xml.parsers.DocumentBuilderFactory;
import org.w3c.dom.Element;

/** Reads the module list from the root pom, so that a new module is checked without touching the tests. */
final class Modules {
    private static final Path ROOT = Path.of("..").toAbsolutePath().normalize();

    static Map<String, JavaClasses> classes() throws Exception {
        Map<String, JavaClasses> result = new LinkedHashMap<>();
        for (String module : texts(ROOT.resolve("pom.xml"), "module")) {
            JavaClasses classes = new ClassFileImporter().importPath(ROOT.resolve(module).resolve("target/classes"));
            if (classes.isEmpty()) throw new IllegalStateException("no classes read from " + module);
            result.put(module, classes);
        }
        return result;
    }

    static List<String> declared(String module) throws Exception {
        return texts(ROOT.resolve(module).resolve("pom.xml"), "dependencies/artifactId");
    }

    private static List<String> texts(Path pom, String what) throws Exception {
        String tag = what.substring(what.indexOf('/') + 1);
        var nodes = DocumentBuilderFactory.newInstance().newDocumentBuilder().parse(pom.toFile()).getElementsByTagName(tag);
        List<String> result = new ArrayList<>();
        for (int i = 0; i < nodes.getLength(); i++) {
            Element node = (Element) nodes.item(i);
            if (!what.contains("/") || node.getParentNode().getNodeName().equals("dependency")) {
                result.add(node.getTextContent().trim());
            }
        }
        return result;
    }
}
