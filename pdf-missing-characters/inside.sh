#!/bin/sh
TEXT='✅ Done ⚠ Check 🔥 Hot, café, Łódź, €5'
report() { # $1 title, $2 extra class path, $3 font name, $4 text (optional)
  echo "== $1"; rm -f /tmp/o.pdf
  java -cp "/app/classes:$2:/app/lib/*" App /tmp/o.pdf "${4:-$TEXT}" ${3:+"$3"} 2>/dev/null
  [ -s /tmp/o.pdf ] || return 0
  echo "  in the PDF: $(pdftotext /tmp/o.pdf - | tr -s ' \n\f' ' ')"
  pdffonts /tmp/o.pdf | awk 'NR > 2 {sub(/^[A-Z]*\+/, ""); print "  font: " $1 ", embedded: " $(NF - 4)}'
}
echo "text: $TEXT"
report "no font chosen" ""
report "installed color font, chosen by name" "" "Noto Color Emoji"
report "font that doesn't exist" "" "No Such Font"
report "font extension with the color font" /app/fonts ColorEmoji
report "font extension with DejaVu Sans" /app/fonts Latin
report "font set: Latin first, then black outline emoji" /app/fonts Report
report "font set, emoji made of several characters" /app/fonts Report "👩‍💻 dev, 🇨🇦 flag"
echo "  (the text comes back, but the page shows a person and a laptop, and the letters C A)"
echo "== check a font before using it"
java -cp /app/classes CanDisplay "$TEXT" /app/fonts/DejaVuSans.ttf /app/fonts/NotoEmoji.ttf
