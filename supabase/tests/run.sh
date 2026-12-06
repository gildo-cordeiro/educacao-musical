#!/usr/bin/env bash
# Runs each *_test.sql on its own throwaway database with every migration applied.
# Connection comes from the usual PG* variables, e.g. PGHOST=localhost PGUSER=postgres.
set -euo pipefail
export PGOPTIONS="${PGOPTIONS:-} -c client_min_messages=warning"
dir="$(cd "$(dirname "$0")" && pwd)"
db="music_school_test_$$"
trap 'psql -d postgres -qc "drop database if exists $db"' EXIT
# Roles are cluster-wide, so they may already exist from an earlier run.
for role in authenticated anon; do
  psql -d postgres -qc "do \$\$ begin create role $role; exception when duplicate_object then null; end \$\$"
done
for test in "$dir"/*_test.sql; do
  psql -d postgres -qc "drop database if exists $db" -c "create database $db"
  run() { psql -d "$db" -q -v ON_ERROR_STOP=1 "$@"; }
  run -f "$dir/auth_stub.sql"
  for f in "$dir"/../migrations/*.sql; do run -f "$f"; done
  run -f "$test"
done
