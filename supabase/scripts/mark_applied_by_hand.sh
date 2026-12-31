#!/usr/bin/env bash
# Before the first automated push, records in Supabase's migration history the migrations that were
# run by hand in the SQL Editor, so db push doesn't run them again. Does nothing once a history exists.
# REMOTE_URL (optional) targets another database, e.g. a local PostgreSQL for testing.
set -euo pipefail
remote="--remote${REMOTE_URL:+=$REMOTE_URL}"
cd "$(dirname "$0")/../.."

history=$(supabase migration list "$remote" --output-format json || true)
if [ "$(jq -r '._tag // ""' <<< "$history")" = "Error" ]; then
  jq -r '"Could not read the migration history: \(.error.code): \(.error.message)"' <<< "$history" >&2
  exit 1
fi
recorded=$(jq '[.migrations[] | select((.remote // "") != "")] | length' <<< "$history")
if [ "$recorded" -gt 0 ]; then
  echo "Migration history already exists; nothing to mark."
  exit 0
fi

sql=supabase/scripts/applied_by_hand.sql
rows=$(supabase db query "$remote" --read-only -f "$sql" --output-format json \
  | jq -c 'if type == "array" then . else .rows end')
if [ "$(jq '[.[] | select((.applied | type) == "boolean")] | length' <<< "$rows")" -ne "$(grep -c "^  ('" "$sql")" ]; then
  echo "Unexpected result from $sql: $rows" >&2
  exit 1
fi
found=$(jq -r '.[] | select(.applied) | .version' <<< "$rows" | xargs)
if [ -z "$found" ]; then
  echo "No migration found in the database; db push will run all of them."
  exit 0
fi

count=$(wc -w <<< "$found")
expected=$(ls supabase/migrations | cut -d_ -f1 | head -n "$count" | xargs)
if [ "$found" != "$expected" ]; then
  echo "Migrations found in the database ($found) are not the first ones in order ($expected)." >&2
  echo "Fix the database before pushing; see docs/migrations.md." >&2
  exit 1
fi

echo "Marking as applied: $found"
supabase migration repair --status applied $found "$remote" --yes
