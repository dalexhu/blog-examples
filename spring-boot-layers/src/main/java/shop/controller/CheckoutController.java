package shop.controller;

import org.springframework.stereotype.Controller;

import shop.service.composite.CheckoutManagerService;

@Controller
public class CheckoutController {
    private final CheckoutManagerService checkout;

    CheckoutController(CheckoutManagerService checkout) {
        this.checkout = checkout;
    }

    public void post(long customerId, long itemId, int qty) {
        checkout.checkout(customerId, itemId, qty);
    }
}
