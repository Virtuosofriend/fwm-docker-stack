#!/bin/sh
# Keeps the free DB-IP Lite country and ASN databases (CC BY 4.0, https://db-ip.com)
# in /geoip for Alloy. DB-IP publishes a new file each month; until it appears,
# the previous month's file stays in place. Alloy reads the files at start-up.
set -eu

DIR=/geoip

fetch() {
  db=$1
  month=$2
  url="https://download.db-ip.com/free/dbip-$db-lite-$month.mmdb.gz"
  tmp="$DIR/.dbip-$db-lite.mmdb.tmp"
  if wget -q -O "$tmp.gz" "$url" && gunzip -f "$tmp.gz" && [ -s "$tmp" ]; then
    mv -f "$tmp" "$DIR/dbip-$db-lite.mmdb"
    echo "$(date -u +%FT%TZ) dbip-$db-lite $month updated"
    return 0
  fi
  rm -f "$tmp" "$tmp.gz"
  return 1
}

while true; do
  month=$(date -u +%Y-%m)
  for db in country asn; do
    stamp="$DIR/.dbip-$db-lite.month"
    if [ "$(cat "$stamp" 2>/dev/null)" != "$month" ]; then
      if fetch "$db" "$month"; then
        echo "$month" > "$stamp"
      elif [ ! -s "$DIR/dbip-$db-lite.mmdb" ]; then
        # First run early in the month: take last month's file
        y=$(date -u +%Y)
        m=$(date -u +%m)
        m=${m#0}
        if [ "$m" -eq 1 ]; then y=$((y - 1)); m=12; else m=$((m - 1)); fi
        last=$(printf "%d-%02d" "$y" "$m")
        fetch "$db" "$last" || echo "$(date -u +%FT%TZ) dbip-$db-lite download failed" >&2
      fi
    fi
  done
  sleep 86400
done
