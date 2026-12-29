#!/usr/bin/env bash
# Runs each *_test.sql on its own throwaway database with every migration applied. A test in migrations/ named
# NNNN_*_test.sql gets only the migrations before NNNN, so it can load data and then run NNNN itself.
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
for test in "$dir"/*_test.sql "$dir"/migrations/*_test.sql; do
  if [[ ! -e "$test" ]]; then continue; fi
  before=9999
  if [[ "$test" == "$dir"/migrations/* ]]; then before="$(basename "$test" | cut -c1-4)"; fi
  psql -d postgres -qc "drop database if exists $db" -c "create database $db"
  run() { psql -d "$db" -q -v ON_ERROR_STOP=1 "$@"; }
  run -f "$dir/auth_stub.sql"
  for f in "$dir"/../migrations/*.sql; do
    if [[ "$(basename "$f" | cut -c1-4)" < "$before" ]]; then run -f "$f"; fi
  done
  if [[ "$before" == 9999 && "$(basename "$test")" != create_school_test.sql ]]; then run -f "$dir/test_logins.sql"; run -f "$dir/test_helpers.sql"; fi
  run -f "$test"
done
