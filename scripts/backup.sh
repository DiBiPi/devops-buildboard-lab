#!/bin/sh
set -eu
umask 077

timestamp=$(date -u +%Y%m%dT%H%M%SZ)
temporary=$(mktemp "/backups/buildboard-${timestamp}-XXXXXXXX.partial")
trap 'rm -f -- "$temporary"' EXIT
trap 'exit 1' HUP INT TERM
archive="${temporary%.partial}.dump"

pg_dump --username="$POSTGRES_USER" --dbname="$POSTGRES_DB" \
    --format=custom --no-owner --no-acl --file="$temporary"
pg_restore --list "$temporary" > /dev/null
mv -- "$temporary" "$archive"

printf '%s\n' "${archive##*/}"
