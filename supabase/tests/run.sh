#!/usr/bin/env bash
# Runs every migration and every *_test.sql on a throwaway local database.
# Connection comes from the usual PG* variables, e.g. PGHOST=localhost PGUSER=postgres.
set -euo pipefail
dir="$(cd "$(dirname "$0")" && pwd)"
db="music_school_test_$$"
psql -d postgres -qc "create database $db"
trap 'psql -d postgres -qc "drop database $db"' EXIT
run() { psql -d "$db" -q -v ON_ERROR_STOP=1 "$@"; }
# The role is cluster-wide, so it may already exist from an earlier run.
psql -d postgres -qc "do \$\$ begin create role authenticated; exception when duplicate_object then null; end \$\$"
run -f "$dir/auth_stub.sql"
for f in "$dir"/../migrations/*.sql; do run -f "$f"; done
for f in "$dir"/*_test.sql; do run -f "$f"; done
