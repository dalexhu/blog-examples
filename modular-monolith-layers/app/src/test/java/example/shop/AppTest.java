package example.shop;

import static org.junit.jupiter.api.Assertions.assertEquals;

import example.shop.dashboard.DashboardService;
import org.junit.jupiter.api.Test;
import org.springframework.core.io.support.PathMatchingResourcePatternResolver;

class AppTest {

    @Test
    void theTopModuleReadsEveryModule() {
        System.out.println("RESULT dashboard: " + new DashboardService().line(1));
    }

    /** Two modules have a mapper/ folder. Without the star, only the first one on the classpath is searched. */
    @Test
    void mapperFilesOfAllModules() throws Exception {
        var resolver = new PathMatchingResourcePatternResolver();
        int one = resolver.getResources("classpath:mapper/*.xml").length;
        int all = resolver.getResources("classpath*:mapper/*.xml").length;
        System.out.println("RESULT mapper files found: classpath: " + one + ", classpath*: " + all);
        assertEquals(1, one);
        assertEquals(2, all);
    }
}
