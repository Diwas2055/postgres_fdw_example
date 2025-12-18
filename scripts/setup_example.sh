#!/usr/bin/env bash
set -euo pipefail

# Simple demo bootstrapper for the subscription_db ↔ webapi_db FDW example.
# Customize by exporting the environment variables below before running.
: "${WEBAPI_DB:=webapi_db}"
: "${SUBSCRIPTION_DB:=subscription_db}"
: "${WEBAPI_ADMIN:=webapi_admin}"
: "${SUBSCRIPTION_READONLY:=subscription_readonly}"
: "${DB_SUPERUSER:=postgres}"
: "${DB_HOST:=localhost}"
: "${DB_PORT:=5432}"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SQL_DIR="$ROOT_DIR/sql"
DOCS_DIR="$ROOT_DIR/docs"
LOG_DIR="$ROOT_DIR/logs"

PSQL_BASE=(psql -h "$DB_HOST" -p "$DB_PORT" -U "$DB_SUPERUSER" -v ON_ERROR_STOP=1)

ensure_db() {
  local db_name="$1"
  if ! "${PSQL_BASE[@]}" -d postgres -tAc "SELECT 1 FROM pg_database WHERE datname='${db_name}'" | grep -q 1; then
    echo "Creating database ${db_name}"
    "${PSQL_BASE[@]}" -d postgres -c "CREATE DATABASE ${db_name};"
  else
    echo "Database ${db_name} already exists; skipping create"
  fi
}

ensure_role() {
  local role_name="$1"
  local role_flags="$2"
  if ! "${PSQL_BASE[@]}" -d postgres -tAc "SELECT 1 FROM pg_roles WHERE rolname='${role_name}'" | grep -q 1; then
    echo "Creating role ${role_name}"
    "${PSQL_BASE[@]}" -d postgres -c "CREATE ROLE ${role_name} ${role_flags};"
  else
    echo "Role ${role_name} already exists; skipping create"
  fi
}

run_sql_file() {
  local db_name="$1"
  local file_path="$2"
  if [[ ! -f "$file_path" ]]; then
    echo "Missing SQL file: $file_path" >&2
    exit 1
  fi
  echo "\n>>> Applying $(basename "$file_path") on ${db_name}"
  "${PSQL_BASE[@]}" -d "$db_name" -f "$file_path"
}

main() {
  ensure_role "$WEBAPI_ADMIN" "WITH LOGIN PASSWORD 'webapi_secure_pass'"
  ensure_role "$SUBSCRIPTION_READONLY" "WITH LOGIN PASSWORD 'subscription_secure_pass'"

  ensure_db "$WEBAPI_DB"
  ensure_db "$SUBSCRIPTION_DB"

  run_sql_file "$SUBSCRIPTION_DB" "$SQL_DIR/subscription_schema.sql"
  run_sql_file "$WEBAPI_DB" "$SQL_DIR/webapi_schema.sql"
  run_sql_file "$WEBAPI_DB" "$SQL_DIR/fdw_setup.sql"

  # 2. Verify all foreign tables are accessible.
  run_sql_file "$WEBAPI_DB" "$SQL_DIR/verify_foreign_tables.sql"

  # 3. Test application-style queries.
  run_sql_file "$WEBAPI_DB" "$SQL_DIR/test_application_queries.sql"

  # 4. Set up monitoring dashboards (views).
  run_sql_file "$WEBAPI_DB" "$SQL_DIR/setup_monitoring.sql"

  # 5. Create materialized views for common queries.
  run_sql_file "$WEBAPI_DB" "$SQL_DIR/materialized_views.sql"

  # 6. Schedule/execute maintenance (runs once, can be cron'd later).
  MAINTENANCE_USER="$DB_SUPERUSER" DB_HOST="$DB_HOST" DB_PORT="$DB_PORT" WEBAPI_DB="$WEBAPI_DB" \
    "$ROOT_DIR/scripts/maintain_fdw.sh"

  # 7. Document usage patterns.
  local usage_file="$DOCS_DIR/usage_notes.md"
  mkdir -p "$DOCS_DIR"
  {
    echo "## Run on $(date -Iseconds)"
    echo "- Databases provisioned: $WEBAPI_DB (local), $SUBSCRIPTION_DB (remote)"
    echo "- Verification: verify_foreign_tables.sql completed"
    echo "- Application tests: test_application_queries.sql completed"
    echo "- Monitoring views: monitoring.fdw_table_stats, monitoring.fdw_active_queries"
    echo "- Materialized views: subscription_summary, active_user_subscriptions"
    echo "- Maintenance: scripts/maintain_fdw.sh executed (ANALYZE, REFRESH, VACUUM)"
    echo
  } >> "$usage_file"

  cat <<INFO
\nSetup complete! Next steps:
  1. Connect to ${WEBAPI_DB} and inspect the foreign tables in schema sub_data.
  2. Run the sample queries in Guide.md (Step 4 & 5) to confirm remote data access.
  3. Adjust credentials/hosts inside sql/fdw_setup.sql for production scenarios.
INFO
}

main "$@"
