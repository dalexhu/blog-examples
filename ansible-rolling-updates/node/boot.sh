# What a server does when it starts. "Rebooting" the container runs this again.
rm -f /run/reboot-required
cat /proc/sys/kernel/random/uuid > /run/boot-id
case $(hostname) in
  web*) sleep 3   # firmware, kernel
        # The service comes up two seconds after SSH, if it is enabled.
        [ ! -e /etc/app-enabled ] || { sleep 2; exec python3 /node/app.py; } & ;;
  lb)   mkdir -p /etc/nginx; cp -n /node/nginx.conf /etc/nginx/nginx.conf.new; mv /etc/nginx/nginx.conf.new /etc/nginx/nginx.conf
        nginx ;;
esac
exec /usr/sbin/sshd -D
