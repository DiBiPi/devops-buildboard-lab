#!/bin/sh
set -eu

if [ "$#" -ne 2 ]; then
    echo "Usage: restore.sh <backup-file.dump> <restore_database>" >&2
    exit 2
fi

filename=$1
target=$2
case "$filename" in
    */*|*[!A-Za-z0-9._-]*) echo "Invalid archive filename" >&2; exit 2 ;;
    buildboard-*.dump) ;;
    *) echo "Expected a buildboard-*.dump archive" >&2; exit 2 ;;
esac
case "$target" in
    *[!a-z0-9_]*|restore_) echo "Invalid database name" >&2; exit 2 ;;
    restore_*) ;;
    *) echo "Restore database name must start with restore_" >&2; exit 2 ;;
esac
if [ "$target" = "$POSTGRES_DB" ] || [ "${#target}" -gt 63 ]; then
    echo "Use a separate database name of at most 63 characters" >&2
    exit 2
fi

archive="/backups/$filename"
pg_restore --list "$archive" > /dev/null
createdb --username="$POSTGRES_USER" -- "$target"

if ! pg_restore --username="$POSTGRES_USER" --dbname="$target" \
    --single-transaction --no-owner --no-acl "$archive"; then
    dropdb --username="$POSTGRES_USER" -- "$target"
    exit 1
fi

printf 'Restored %s into %s\n' "$filename" "$target"
