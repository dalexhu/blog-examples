package example.billing;

/** Exchange rates to our own currency. Null when there is none for today. */
public interface Rates {
    Double today(String currency);
}
