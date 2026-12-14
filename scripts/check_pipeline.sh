#!/bin/sh
set -eu

base_url="http://127.0.0.1:${APP_PORT:-8080}"

docker compose config --quiet
docker compose up --build --wait --wait-timeout 120
curl --fail --silent --show-error "$base_url/healthz"
curl --fail --silent --show-error "$base_url/readyz"

docker compose exec -T db psql -X -v ON_ERROR_STOP=1 -U buildboard -d buildboard \
    -c "INSERT INTO builds VALUES ('ci-before-backup', 'Linux', 'passed') ON CONFLICT DO NOTHING;"
archive=$(docker compose exec -T db sh /lab/backup.sh)
docker compose exec -T db psql -X -v ON_ERROR_STOP=1 -U buildboard -d buildboard \
    -c "DELETE FROM builds WHERE build_id = 'ci-before-backup';"
docker compose exec -T db sh /lab/restore.sh "$archive" restore_ci

source_count=$(docker compose exec -T db psql -XAt -U buildboard -d buildboard \
    -c "SELECT count(*) FROM builds WHERE build_id = 'ci-before-backup';")
restored_status=$(docker compose exec -T db psql -XAt -U buildboard -d restore_ci \
    -c "SELECT status FROM builds WHERE build_id = 'ci-before-backup';")
test "$source_count" = "0"
test "$restored_status" = "passed"

curl --fail --silent --show-error "$base_url/builds" | python3 -c \
    'import json, sys; data = json.load(sys.stdin); assert [build["id"] for build in data["builds"]] == ["demo-linux-001", "demo-win-001"]'
printf '\nHealth checks, API data and isolated backup restore passed.\n'
