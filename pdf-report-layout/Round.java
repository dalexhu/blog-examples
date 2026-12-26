import java.math.RoundingMode;
import java.text.DecimalFormat;

/** The same number, rounded the way DecimalFormat does by default and the way most people expect. */
public class Round {
    public static void main(String[] args) {
        var format = new DecimalFormat("0.00");
        System.out.println("  Java, DecimalFormat                 " + format.format(94.125));
        format.setRoundingMode(RoundingMode.HALF_UP);
        System.out.println("  Java, DecimalFormat with HALF_UP    " + format.format(94.125));
    }
}
