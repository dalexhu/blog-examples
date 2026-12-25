package shop.util;

import org.springframework.stereotype.Component;

/** Knows how to send a mail, and nothing about orders. */
@Component
public class MailService {
    public int sent;

    public void send(String to, String text) {
        sent++;
    }
}
