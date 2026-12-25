package example.billing;

/** cents is the price in the currency of the order. */
public record Order(String id, String kind, String currency, long cents) {}
