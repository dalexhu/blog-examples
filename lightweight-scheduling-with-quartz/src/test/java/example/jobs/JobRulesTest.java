package example.jobs;

import static com.tngtech.archunit.lang.syntax.ArchRuleDefinition.classes;

import com.tngtech.archunit.core.importer.ImportOption.DoNotIncludeTests;
import com.tngtech.archunit.junit.AnalyzeClasses;
import com.tngtech.archunit.junit.ArchTest;
import com.tngtech.archunit.lang.ArchRule;
import org.quartz.Job;

@AnalyzeClasses(packages = "example.jobs", importOptions = DoNotIncludeTests.class)
class JobRulesTest {

    @ArchTest
    static final ArchRule everyJobGoesThroughTheRunner = classes()
            .that().implement(Job.class)
            .should().be(JobRunner.class)
            .because("a job beside JobRunner leaves no history and is not in the job table");
}
