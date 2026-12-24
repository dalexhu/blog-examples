package demo;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.context.annotation.Lazy;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.transaction.support.TransactionTemplate;

@SpringBootApplication
public class App {
    public static void main(String[] args) {
        var context = SpringApplication.run(App.class, args);
        var orders = context.getBean(Orders.class);
        var importer = context.getBean(Importer.class);
        var db = context.getBean(JdbcClient.class);
        System.out.println("bean class: " + orders.getClass().getSimpleName().replaceAll("\\$\\$.*", "\\$\\$..."));
        // Every case saves two rows and fails before the third: 0 rows left means it was rolled back.
        run(db, "called from outside", orders::saveAll);
        run(db, "this.saveAll()", orders::importWithThis);
        run(db, "annotation on the outer method", orders::importAnnotated);
        run(db, "another bean calls it", importer::run);
        run(db, "injected self", orders::importWithSelf);
        run(db, "TransactionTemplate", orders::importWithTemplate);
        run(db, "checked exception", orders::saveAllChecked);
        run(db, "checked exception, rollbackFor", orders::saveAllRollbackFor);
        run(db, "exception caught inside", orders::saveAllCaught);
        run(db, "final method", orders::saveAllFinal);
        run(db, "log row via this, REQUIRES_NEW", orders::failWithLogThis);
        run(db, "log row via other bean, REQUIRES_NEW", orders::failWithLogBean);
    }

    interface Case { void run() throws Exception; }

    static void run(JdbcClient db, String name, Case c) {
        db.sql("delete from orders").update();
        String error = "no exception";
        try { c.run(); } catch (Exception e) { error = e.getClass().getSimpleName(); }
        System.out.printf("   %-38s %d row(s) left   %s%n", name, db.sql("select count(*) from orders").query(Integer.class).single(), error);
    }
}

@Service
class Importer {
    private final Orders orders;
    Importer(Orders orders) { this.orders = orders; }
    void run() { orders.saveAll(); }
}

@Service
class AuditLog {
    private final JdbcClient db;
    AuditLog(JdbcClient db) { this.db = db; }
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void add() { db.sql("insert into orders values ('log')").update(); }
}

@Service
class Orders {
    private final JdbcClient db;
    private final Orders self;
    private final AuditLog log;
    private final TransactionTemplate tx;

    Orders(JdbcClient db, @Lazy Orders self, AuditLog log, TransactionTemplate tx) {
        this.db = db; this.self = self; this.log = log; this.tx = tx;
    }

    private void insertTwoThenFail() {
        db.sql("insert into orders values ('a')").update();
        db.sql("insert into orders values ('b')").update();
        throw new IllegalStateException("active=" + TransactionSynchronizationManager.isActualTransactionActive());
    }

    @Transactional
    public void saveAll() { insertTwoThenFail(); }

    public void importWithThis() { this.saveAll(); }

    @Transactional
    public void importAnnotated() { this.saveAll(); }

    public void importWithSelf() { self.saveAll(); }

    public void importWithTemplate() { tx.executeWithoutResult(status -> insertTwoThenFail()); }

    @Transactional
    public void saveAllChecked() throws Exception {
        try { insertTwoThenFail(); } catch (IllegalStateException e) { throw new java.io.IOException(e); }
    }

    @Transactional(rollbackFor = Exception.class)
    public void saveAllRollbackFor() throws Exception { saveAllChecked(); }

    @Transactional
    public void saveAllCaught() {
        try { insertTwoThenFail(); } catch (IllegalStateException e) { /* logged and ignored */ }
    }

    @Transactional
    public final void saveAllFinal() { insertTwoThenFail(); }

    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void addLog() { db.sql("insert into orders values ('log')").update(); }

    @Transactional
    public void failWithLogThis() { this.addLog(); insertTwoThenFail(); }

    @Transactional
    public void failWithLogBean() { log.add(); insertTwoThenFail(); }
}
