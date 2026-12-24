import java.awt.Font;
import java.io.File;

/** Which characters of a text does a font file not have? Arguments: text, font files. */
public class CanDisplay {
    public static void main(String[] args) throws Exception {
        for (int i = 1; i < args.length; i++) {
            var font = Font.createFont(Font.TRUETYPE_FONT, new File(args[i]));
            var missing = new StringBuilder();
            args[0].codePoints().filter(c -> c != ' ' && !font.canDisplay(c)).forEach(missing::appendCodePoint);
            System.out.println("  " + font.getFamily() + " does not have: " + (missing.isEmpty() ? "-" : missing));
        }
    }
}
