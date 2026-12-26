package demo;

import org.junit.jupiter.api.*;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;

/** Five test classes. How often does the application start? Tags: same, own. */
class ContextsTest {
    @Nested @Tag("same") @SpringBootTest class A { @Test void runs() {} }
    @Nested @Tag("same") @SpringBootTest class B { @Test void runs() {} }
    @Nested @Tag("same") @SpringBootTest class C { @Test void runs() {} }
    @Nested @Tag("same") @SpringBootTest class D { @Test void runs() {} }
    @Nested @Tag("same") @SpringBootTest class E { @Test void runs() {} }

    @Nested @Tag("own") @SpringBootTest class F { @Test void runs() {} }
    @Nested @Tag("own") @SpringBootTest @TestPropertySource(properties = "limit=1") class G { @Test void runs() {} }
    @Nested @Tag("own") @SpringBootTest @TestPropertySource(properties = "limit=2") class H { @Test void runs() {} }
    @Nested @Tag("own") @SpringBootTest class I { @MockitoBean App.Mails mails; @Test void runs() {} }
    @Nested @Tag("own") @SpringBootTest class J { @MockitoBean App.Stock stock; @Test void runs() {} }
}
