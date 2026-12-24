package example.events;

public interface EventHandler {
    /** Stored in the table, so do not rename it while old rows exist. */
    String name();

    String eventType();

    /** Runs in its own transaction, together with the update that marks the run as DONE. */
    void handle(long eventId, String ref);
}
