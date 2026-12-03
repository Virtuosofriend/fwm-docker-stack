#!/usr/bin/env bash
# One-off: copy the proxy's anonymous volumes (certs, vhost.d, html) and the
# companion's /etc/acme.sh (kept in its container layer) into the named
# volumes that docker-compose.yml now uses. Run on the server, from this
# folder, while the OLD containers still run:
#
#   ./migrate-volumes.sh
#   docker compose pull && docker compose up -d --remove-orphans
#
# Rollback: put the old image names back in docker-compose.yml and run
# `docker compose up -d`; the named volumes work with the old images too.
# The old anonymous volumes are left untouched.
set -euo pipefail

PROXY=nginx-proxy
COMPANION=letsencrypt
BACKUP_DIR=${BACKUP_DIR:-$HOME/proxy-migration-$(date +%Y%m%d-%H%M%S)}

source_volume() {
  docker inspect "$PROXY" --format "{{range .Mounts}}{{if eq .Destination \"$1\"}}{{.Name}}{{end}}{{end}}"
}

ensure_empty_volume() {
  docker volume create "$1" >/dev/null
  if [ -n "$(docker run --rm -v "$1":/v alpine:3 ls -A /v)" ]; then
    echo "Volume $1 is not empty: already migrated? Remove it first to run again." >&2
    exit 1
  fi
}

mkdir -p "$BACKUP_DIR"

for pair in certs:/etc/nginx/certs vhost:/etc/nginx/vhost.d html:/usr/share/nginx/html; do
  name=${pair%%:*}
  path=${pair#*:}
  src=$(source_volume "$path")
  dest=fwm_proxy_$name
  if [ -z "$src" ]; then
    echo "No volume mounted at $path in $PROXY" >&2
    exit 1
  fi
  ensure_empty_volume "$dest"
  docker run --rm -v "$src":/from:ro -v "$dest":/to -v "$BACKUP_DIR":/backup alpine:3 \
    sh -c "cp -a /from/. /to/ && tar -czf /backup/$name.tgz -C /from ."
  echo "$path: $src -> $dest ($(docker run --rm -v "$dest":/v alpine:3 sh -c 'find /v -type f | wc -l') files)"
done

ensure_empty_volume fwm_proxy_acme
docker cp "$COMPANION":/etc/acme.sh - > "$BACKUP_DIR/acme.tar"
docker run --rm -i -v fwm_proxy_acme:/to alpine:3 tar -x -C /to --strip-components=1 < "$BACKUP_DIR/acme.tar"
echo "/etc/acme.sh: $COMPANION -> fwm_proxy_acme ($(docker run --rm -v fwm_proxy_acme:/v alpine:3 sh -c 'find /v -type f | wc -l') files)"

echo "Backups in $BACKUP_DIR"
