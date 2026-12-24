#!/bin/sh
TEXT='Order 订单 42, café, Łódź, €5'
report() { # $1 title, $2 extra class path, $3 font name
  echo "== $1"; rm -f /tmp/o.pdf
  java -cp "/app/classes:$2:/app/lib/*" App /tmp/o.pdf "$TEXT" ${3:+"$3"} 2>/dev/null
  [ -f /tmp/o.pdf ] || return 0
  echo "  in the PDF: $(pdftotext /tmp/o.pdf - | head -1)"
  pdffonts /tmp/o.pdf | awk 'NR > 2 {sub(/^[A-Z]*\+/, ""); print "  font: " $1 ", embedded: " $(NF - 4)}'
}
echo "text: $TEXT"
echo "installed fonts with Chinese: $(fc-list :lang=zh family | sort -u | paste -sd, -)"
report "no font chosen" ""
report "installed font, chosen by name" "" "Droid Sans Fallback"
report "font that doesn't exist" "" "No Such Font"
report "font extension with the Chinese font" /app/fonts Chinese
report "font set: Latin first, then Chinese" /app/fonts Report
echo "== check a font before using it"
java -cp /app/classes CanDisplay "$TEXT" /app/fonts/DroidSansFallback.ttf /app/fonts/DejaVuSans.ttf
