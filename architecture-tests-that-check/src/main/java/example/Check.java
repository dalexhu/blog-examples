package example;

import static com.tngtech.archunit.lang.syntax.ArchRuleDefinition.noClasses;

import com.tngtech.archunit.ArchConfiguration;
import com.tngtech.archunit.core.domain.JavaClasses;
import com.tngtech.archunit.core.importer.ClassFileImporter;
import com.tngtech.archunit.lang.ArchRule;
import com.tngtech.archunit.library.freeze.FreezingArchRule;
import example.shop.orders.OrderService;
import example.shop.orders.OrderTable;
import example.shop.shipping.ShippingService;
import example.shop.shipping.UsesTheClass;
import example.shop.shipping.UsesTheClassToo;
import example.shop.shipping.UsesTheConstant;
import example.shop.shipping.UsesTheName;
import example.shop.shipping.UsesTheRuntimeConstant;
import example.shop.shipping.UsesTheSql;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;

/** The same small rule, tried on code that breaks it in different ways. */
public class Check {
    static ArchRule rule(String from, String to) {
        return noClasses().that().resideInAPackage(from)
                .should().dependOnClassesThat().haveFullyQualifiedName(to)
                .because("shipping asks OrderService");
    }

    static JavaClasses code(Class<?>... more) {
        var all = new java.util.ArrayList<Class<?>>(List.of(OrderTable.class, OrderService.class, ShippingService.class));
        all.addAll(List.of(more));
        return new ClassFileImporter().importClasses(all);
    }

    static void run(String label, ArchRule rule, JavaClasses classes) {
        String outcome;
        try {
            rule.check(classes);
            outcome = "passes";
        } catch (AssertionError e) {
            String m = e.getMessage();
            outcome = m.contains("failed to check any classes") ? "FAILS: the rule matched no classes"
                    : "FAILS: " + m.lines().skip(1).count() + " violation(s)";
        }
        System.out.printf("   %-44s %s%n", label, outcome);
    }

    public static void main(String[] args) throws Exception {
        String table = "example.shop.orders.OrderTable";
        ArchRule good = rule("..shipping..", table);

        System.out.println("== ways to break the rule");
        run("nothing wrong", good, code());
        run("uses the class", good, code(UsesTheClass.class));
        run("uses a compile-time constant of the class", good, code(UsesTheConstant.class));
        run("uses a static final set at run time", good, code(UsesTheRuntimeConstant.class));
        run("names the table in SQL", good, code(UsesTheSql.class));
        run("loads the class by name", good, code(UsesTheName.class));

        System.out.println("== a typing mistake in the rule, on code that breaks it");
        run("written correctly", good, code(UsesTheClass.class));
        run("mistake in the part being checked", rule("..shiping..", table), code(UsesTheClass.class));
        run("mistake in what is forbidden", rule("..shipping..", "example.shop.orders.OrdersTable"), code(UsesTheClass.class));

        System.out.println("== freezing what is already wrong");
        Path store = Files.createTempDirectory("frozen");
        ArchConfiguration.get().setProperty("freeze.store.default.path", store.toString());
        ArchConfiguration.get().setProperty("freeze.store.default.allowStoreCreation", "true");
        ArchRule frozen = FreezingArchRule.freeze(good);
        run("first run, one old violation", frozen, code(UsesTheClass.class));
        run("a second class does the same", frozen, code(UsesTheClass.class, UsesTheClassToo.class));
        run("the old one is fixed", frozen, code());
        run("the old one comes back", frozen, code(UsesTheClass.class));
    }
}
