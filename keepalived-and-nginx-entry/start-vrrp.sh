#!/bin/sh
# start-vrrp.sh <priority> <weight> <preempt|nopreempt> <alive|deep>
# Writes the keepalived configuration for this node and starts keepalived.
set -eu
ME=$(ip -4 -o addr show eth0 | awk '{print $4}' | cut -d/ -f1 | grep -v '^192.0.2.100$' | head -1)
[ "$ME" = 192.0.2.11 ] && PEER=192.0.2.12 || PEER=192.0.2.11
[ "$3" = nopreempt ] && PREEMPT=nopreempt || PREEMPT=
rm -f /tmp/maintenance

cat > /usr/local/bin/check.sh <<SCRIPT
#!/bin/sh
[ ! -e /tmp/maintenance ] && exec curl -fs -m 1 -o /dev/null http://127.0.0.1:8080/$4
exit 1
SCRIPT
chmod 755 /usr/local/bin/check.sh

cat > /etc/keepalived/keepalived.conf <<CONF
global_defs {
    enable_script_security
    script_user root
}
vrrp_script chk_nginx {
    script "/usr/local/bin/check.sh"
    interval 1
    timeout 2
    fall 2
    rise 2
    weight $2          # 0: a failed check means FAULT. -20: the priority drops by 20
}
vrrp_instance ENTRY {
    state BACKUP
    interface eth0
    virtual_router_id 77
    priority $1
    advert_int 1
    $PREEMPT
    unicast_src_ip $ME
    unicast_peer {
        $PEER
    }
    virtual_ipaddress {
        192.0.2.100/24
    }
    track_script {
        chk_nginx
    }
}
CONF
keepalived -t
exec keepalived --dont-fork --log-console >> /var/log/keepalived.log 2>&1
