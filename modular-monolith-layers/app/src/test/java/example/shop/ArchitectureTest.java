package example.shop;

import static com.tngtech.archunit.lang.syntax.ArchRuleDefinition.noClasses;
import static org.junit.jupiter.api.Assertions.assertEquals;

import com.tngtech.archunit.core.domain.JavaClasses;
import java.util.HashMap;
import java.util.Map;
import java.util.TreeSet;
import org.junit.jupiter.api.Test;

class ArchitectureTest {

    /** Maven passes dependencies on, so a module can use one its pom never mentions. The compiler accepts that. */
    @Test
    void everyModuleDeclaresWhatItUses() throws Exception {
        Map<String, JavaClasses> modules = Modules.classes();
        Map<String, String> owner = new HashMap<>();
        modules.forEach((module, classes) -> classes.forEach(c -> owner.put(c.getName(), module)));

        var undeclared = new TreeSet<String>();
        for (var module : modules.entrySet()) {
            var declared = Modules.declared(module.getKey());
            module.getValue().forEach(c -> c.getDirectDependenciesFromSelf().forEach(d -> {
                String target = owner.get(d.getTargetClass().getName());
                if (target != null && !target.equals(module.getKey()) && !declared.contains(target)) {
                    undeclared.add(module.getKey() + " uses " + target + " but its pom does not say so");
                }
            }));
        }
        assertEquals("[]", undeclared.toString());
        System.out.println("RESULT every module declares what it uses: " + modules.keySet());
    }

    /** Inside a module the compiler does not help: these are all public classes of one jar. */
    @Test
    void controllersGoThroughServices() throws Exception {
        for (JavaClasses classes : Modules.classes().values()) {
            noClasses().that().resideInAPackage("..controller..")
                    .should().dependOnClassesThat().resideInAPackage("..mapper..")
                    .allowEmptyShould(true).check(classes);
            noClasses().that().resideInAPackage("..service..")
                    .should().dependOnClassesThat().resideInAPackage("..controller..")
                    .allowEmptyShould(true).check(classes);
        }
        System.out.println("RESULT controller -> service -> mapper holds in every module");
    }

    /** Another module's tables are its own business: call its service. */
    @Test
    void mappersStayInsideTheirModule() throws Exception {
        Map<String, JavaClasses> modules = Modules.classes();
        for (var module : modules.entrySet()) {
            for (String other : modules.keySet()) {
                if (!other.equals(module.getKey())) {
                    noClasses().should().dependOnClassesThat().resideInAPackage("example.shop." + other + ".mapper..")
                            .check(module.getValue());
                }
            }
        }
        System.out.println("RESULT no module uses another module's mapper");
    }
}
