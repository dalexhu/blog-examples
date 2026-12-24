FROM nginx:1.30-alpine
RUN apk add --no-cache keepalived nftables curl iputils-arping python3
COPY nginx.conf /etc/nginx/nginx.conf
COPY start-vrrp.sh watch.py connections.py /
RUN chmod +x /start-vrrp.sh && mkdir -p /etc/keepalived \
 && dd if=/dev/zero of=/usr/share/nginx/html/big.bin bs=1M count=20 2>/dev/null
# nginx runs in the background, so the "machine" survives when nginx is killed
CMD ["sh", "-c", "nginx; exec tail -f /dev/null"]
