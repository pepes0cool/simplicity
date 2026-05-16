#!/bin/sh

CERT_DIR="/etc/letsencrypt/live/api.simplicityfitness.site"
FULLCHAIN="$CERT_DIR/fullchain.pem"
PRIVKEY="$CERT_DIR/privkey.pem"

if [ ! -f "$FULLCHAIN" ]; then
    echo "SSL certificates not found. Generating self-signed certificates for bootstrap..."
    mkdir -p "$CERT_DIR"
    openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
        -keyout "$PRIVKEY" \
        -out "$FULLCHAIN" \
        -subj "/CN=api.simplicityfitness.site"
fi

exec nginx -g "daemon off;"
