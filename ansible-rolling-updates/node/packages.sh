# Two versions of a tiny package: 1.0 is installed, 1.1 waits in a local repository and asks for a reboot.
set -eu
mkdir -p /repo; cd /repo
for v in 1.0 1.1; do
  p=/tmp/p$v; mkdir -p $p/DEBIAN $p/usr/share/zlab-app; echo $v > $p/usr/share/zlab-app/version
  printf 'Package: zlab-app\nVersion: %s\nArchitecture: all\nMaintainer: demo <demo@example.com>\nDescription: demo\n' $v > $p/DEBIAN/control
  [ $v = 1.0 ] || { printf '#!/bin/sh\ntouch /run/reboot-required\n' > $p/DEBIAN/postinst; chmod 755 $p/DEBIAN/postinst; }
  dpkg-deb -b $p zlab-app_$v.deb >/dev/null
done
dpkg -i zlab-app_1.0.deb >/dev/null
f=zlab-app_1.1.deb
{ dpkg-deb -f $f; echo "Filename: ./$f"; echo "Size: $(stat -c %s $f)"; echo "SHA256: $(sha256sum $f | cut -d' ' -f1)"; } > Packages
rm -f /etc/apt/sources.list.d/*; echo 'deb [trusted=yes] file:/repo ./' > /etc/apt/sources.list
rm -rf /var/lib/apt/lists/*; touch /etc/app-enabled
