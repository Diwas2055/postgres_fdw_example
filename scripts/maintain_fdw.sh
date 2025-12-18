#!/usr/bin/env bash
set -euo pipefail

: "${WEBAPI_DB:=webapi_db}"
: "${WEBAPI_ADMIN:=webapi_admin}"
: "${DB_HOST:=localhost}"
: "${DB_PORT:=5432}"
: "${MAINTENANCE_USER:=$WEBAPI_ADMIN}"

PSQL_BASE=(psql -h "$DB_HOST" -p "$DB_PORT" -U "$MAINTENANCE_USER" -v ON_ERROR_STOP=1)

LOG_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/logs"
mkdir -p "$LOG_DIR"
LOG_FILE="$LOG_DIR/maintenance.log"

{
  echo "[$(date -Iseconds)] Starting FDW maintenance"
  "${PSQL_BASE[@]}" -d "$WEBAPI_DB" <<'SQL'
ANALYZE sub_data.subscriptions;
ANALYZE sub_data.plans;
ANALYZE sub_data.payment_methods;
ANALYZE sub_data.invoices;

REFRESH MATERIALIZED VIEW subscription_summary;
REFRESH MATERIALIZED VIEW active_user_subscriptions;

VACUUM ANALYZE users;
VACUUM ANALYZE api_keys;
VACUUM ANALYZE sessions;
SQL
  echo "[$(date -Iseconds)] Maintenance completed"
} | tee -a "$LOG_FILE"
