package shop;

import static com.tngtech.archunit.lang.syntax.ArchRuleDefinition.classes;
import static com.tngtech.archunit.lang.syntax.ArchRuleDefinition.methods;
import static com.tngtech.archunit.lang.syntax.ArchRuleDefinition.noClasses;

import java.util.LinkedHashMap;
import java.util.Map;

import org.apache.ibatis.annotations.Select;

import com.tngtech.archunit.core.domain.JavaClass;
import com.tngtech.archunit.lang.ArchCondition;
import com.tngtech.archunit.lang.ArchRule;
import com.tngtech.archunit.lang.ConditionEvents;
import com.tngtech.archunit.lang.SimpleConditionEvent;

/** The arrows of the diagram as rules. */
class Rules {
    static final String CONTROLLER = "..controller..", BASIC = "..service.basic..",
            COMPOSITE = "..service.composite..", TABLE = "..mapper.table..", READ = "..mapper.read..";

    static Map<String, ArchRule> all() {
        var rules = new LinkedHashMap<String, ArchRule>();
        rules.put("controller -> mapper", noClasses().that().resideInAPackage(CONTROLLER)
                .should().dependOnClassesThat().resideInAPackage("..mapper.."));
        rules.put("composite -> table mapper", noClasses().that().resideInAPackage(COMPOSITE)
                .should().dependOnClassesThat(isMapper(TABLE)));
        rules.put("basic -> composite", noClasses().that().resideInAPackage(BASIC)
                .should().dependOnClassesThat().resideInAPackage(COMPOSITE));
        rules.put("basic -> other table's mapper", classes().that().resideInAPackage(BASIC)
                .should(useOnlyTheirOwnMapper()));
        rules.put("read mapper writes", methods().that().areDeclaredInClassesThat(isMapper(READ))
                .should().beAnnotatedWith(Select.class));
        rules.put("basic -> basic (avoid)", classes().that().resideInAPackage(BASIC)
                .should(notUseEachOther()));
        return rules;
    }

    // Records nested in a mapper are plain data; only the interface itself is the way to the table.
    private static com.tngtech.archunit.base.DescribedPredicate<JavaClass> isMapper(String where) {
        return JavaClass.Predicates.resideInAPackage(where).and(JavaClass.Predicates.INTERFACES);
    }

    private static ArchCondition<JavaClass> useOnlyTheirOwnMapper() {
        return new ArchCondition<>("use only their own mapper") {
            @Override
            public void check(JavaClass service, ConditionEvents events) {
                String own = service.getSimpleName().replace("Service", "Mapper");
                service.getDirectDependenciesFromSelf().stream()
                        .filter(d -> isMapper("..mapper..").test(d.getTargetClass()))
                        .filter(d -> !d.getTargetClass().getSimpleName().equals(own))
                        .forEach(d -> events.add(SimpleConditionEvent.violated(service, d.getDescription())));
            }
        };
    }

    private static ArchCondition<JavaClass> notUseEachOther() {
        return new ArchCondition<>("not use each other") {
            @Override
            public void check(JavaClass service, ConditionEvents events) {
                service.getDirectDependenciesFromSelf().stream()
                        .filter(d -> JavaClass.Predicates.resideInAPackage(BASIC).test(d.getTargetClass()))
                        .filter(d -> !d.getTargetClass().equals(service))
                        .forEach(d -> events.add(SimpleConditionEvent.violated(service, d.getDescription())));
            }
        };
    }
}
