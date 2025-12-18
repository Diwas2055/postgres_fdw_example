-- setup_monitoring.sql
-- Creates lightweight monitoring views for postgres_fdw activity.

CREATE SCHEMA IF NOT EXISTS monitoring;
SET search_path TO monitoring;

CREATE OR REPLACE VIEW fdw_table_stats AS
SELECT 
    now() AS captured_at,
    schemaname,
    tablename,
    seq_scan,
    seq_tup_read,
    idx_scan,
    idx_tup_fetch,
    n_tup_ins,
    n_tup_upd,
    n_tup_del
FROM pg_stat_user_tables
WHERE schemaname = 'sub_data'
ORDER BY seq_tup_read DESC;

CREATE OR REPLACE VIEW fdw_active_queries AS
SELECT 
    pid,
    usename,
    state,
    wait_event_type,
    wait_event,
    query_start,
    state_change,
    left(query, 200) AS query
FROM pg_stat_activity
WHERE query LIKE '%sub_data%';
