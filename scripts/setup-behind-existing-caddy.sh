#!/usr/bin/env sh
set -eu

CADDY_CONTAINER="${1:-}"
CADDY_NETWORK="${2:-}"

if ! command -v docker >/dev/null 2>&1; then
    echo "Docker is not installed or not on PATH." >&2
    exit 1
fi

if ! docker compose version >/dev/null 2>&1; then
    echo "Docker Compose v2 is not available. Install the docker compose plugin first." >&2
    exit 1
fi

if [ -z "$CADDY_CONTAINER" ]; then
    CADDY_CONTAINERS=$(docker ps --format '{{.Names}} {{.Image}}' | awk 'tolower($0) ~ /caddy/ { print $1 }')
    CADDY_COUNT=$(printf '%s\n' "$CADDY_CONTAINERS" | sed '/^$/d' | wc -l | tr -d ' ')

    if [ "$CADDY_COUNT" = "0" ]; then
        echo "No running Caddy container was found." >&2
        echo "Run 'docker ps' and pass the Caddy container name manually:" >&2
        echo "./scripts/setup-behind-existing-caddy.sh <caddy-container-name>" >&2
        exit 1
    fi

    if [ "$CADDY_COUNT" != "1" ]; then
        echo "Multiple Caddy-like containers were found:" >&2
        printf '%s\n' "$CADDY_CONTAINERS" >&2
        echo "Pass the correct one manually:" >&2
        echo "./scripts/setup-behind-existing-caddy.sh <caddy-container-name>" >&2
        exit 1
    fi

    CADDY_CONTAINER="$CADDY_CONTAINERS"
fi

if ! docker inspect "$CADDY_CONTAINER" >/dev/null 2>&1; then
    echo "Container '$CADDY_CONTAINER' does not exist." >&2
    exit 1
fi

if [ -z "$CADDY_NETWORK" ]; then
    CADDY_NETWORK=$(docker inspect "$CADDY_CONTAINER" --format '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' | grep -Ev '^(bridge|host|none)$' | head -n 1 || true)
fi

if [ -z "$CADDY_NETWORK" ]; then
    CADDY_NETWORK="caddy_proxy"
    docker network create "$CADDY_NETWORK" >/dev/null 2>&1 || true
    docker network connect "$CADDY_NETWORK" "$CADDY_CONTAINER" >/dev/null 2>&1 || true
fi

cat > .env <<EOF
CADDY_NETWORK=$CADDY_NETWORK
EOF

docker compose up -d

cat <<EOF

Axuryn update server is running behind the existing Caddy setup.

Existing Caddy container: $CADDY_CONTAINER
Shared Docker network:    $CADDY_NETWORK
Axuryn container:         axuryn-update-server

Add this block to the existing Caddyfile that belongs to $CADDY_CONTAINER:

updates.axuryn.de {
    encode zstd gzip
    reverse_proxy axuryn-update-server:8080
}

Then reload the existing Caddy container, for example:

docker exec $CADDY_CONTAINER caddy reload --config /etc/caddy/Caddyfile

After uploading release artifacts, test:

curl -I http://127.0.0.1:8088/axuryn-studio/latest.yml
curl -I https://updates.axuryn.de/axuryn-studio/latest.yml
EOF
