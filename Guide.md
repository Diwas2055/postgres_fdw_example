# postgres_fdw Setup Guide: subscription_db ↔ webapi_db

## Scenario Overview

This setup connects two PostgreSQL databases:
- **webapi_db** (local) - Web API application database
- **subscription_db** (remote) - Subscription management database

The webapi_db will access subscription data from subscription_db using postgres_fdw for real-time queries without data duplication.

## Architecture

```
┌─────────────────────────────────────────┐
│          webapi_db (Local)              │
│  ┌───────────────────────────────────┐  │
│  │   Native Tables:                  │  │
│  │   - users                         │  │
│  │   - api_keys                      │  │
│  │   - sessions                      │  │
│  └───────────────────────────────────┘  │
│                                          │
│  ┌───────────────────────────────────┐  │
│  │   Foreign Schema: sub_data        │  │
│  │   (from subscription_db)          │  │
│  │   - subscriptions                 │  │
│  │   - plans                         │  │
│  │   - payment_methods               │  │
│  │   - invoices                      │  │
│  └───────────────────────────────────┘  │
│                    ↓                     │
│           postgres_fdw connection        │
└────────────────────┼────────────────────┘
                     ↓
┌─────────────────────────────────────────┐
│      subscription_db (Remote)           │
│  ┌───────────────────────────────────┐  │
│  │   Tables:                         │  │
│  │   - subscriptions                 │  │
│  │   - plans                         │  │
│  │   - payment_methods               │  │
│  │   - invoices                      │  │
│  │   - subscription_history          │  │
│  └───────────────────────────────────┘  │
└─────────────────────────────────────────┘
```

## Step 1: Configuration Files

### Configuration for webapi_db → subscription_db

Create `fdw_webapi_to_subscription.conf`:

```bash
# ===== LOCAL DATABASE (webapi_db) =====
LOCAL_HOST=localhost
LOCAL_PORT=5432
LOCAL_DB=webapi_db
LOCAL_USER=webapi_admin
LOCAL_PASSWORD=webapi_secure_pass

# ===== REMOTE DATABASE (subscription_db) =====
REMOTE_HOST=subscription-db.internal.company.com
REMOTE_PORT=5432
REMOTE_DB=subscription_db
REMOTE_USER=subscription_readonly
REMOTE_PASSWORD=subscription_secure_pass

# ===== FOREIGN DATA WRAPPER CONFIG =====
FOREIGN_SERVER_NAME=subscription_server
FOREIGN_SCHEMA=public
LOCAL_SCHEMA=sub_data

# Import specific tables only
TABLES_TO_IMPORT=subscriptions,plans,payment_methods,invoices

# Exclude sensitive tables
TABLES_TO_EXCLUDE=

# ===== SSL CONFIGURATION =====
USE_SSL=true
SSL_MODE=verify-full
SSL_CERT_PATH=/etc/ssl/certs/client-cert.pem
SSL_KEY_PATH=/etc/ssl/private/client-key.pem
SSL_ROOT_CERT_PATH=/etc/ssl/certs/ca-cert.pem

# ===== PERFORMANCE TUNING =====
BATCH_SIZE=500
FETCH_SIZE=5000
ENABLE_PARALLEL=false
PARALLEL_WORKERS=2

# ===== USER MAPPING =====
MAP_PUBLIC=false
LOCAL_USER_FOR_MAPPING=webapi_admin

# ===== ADVANCED OPTIONS =====
EXTRA_SERVER_OPTIONS=
EXTRA_TABLE_OPTIONS=
USE_REMOTE_ESTIMATE=true
```

### Optional: Reverse Configuration (subscription_db → webapi_db)

Create `fdw_subscription_to_webapi.conf`:

```bash
# ===== LOCAL DATABASE (subscription_db) =====
LOCAL_HOST=localhost
LOCAL_PORT=5432
LOCAL_DB=subscription_db
LOCAL_USER=subscription_admin
LOCAL_PASSWORD=subscription_secure_pass

# ===== REMOTE DATABASE (webapi_db) =====
REMOTE_HOST=webapi-db.internal.company.com
REMOTE_PORT=5432
REMOTE_DB=webapi_db
REMOTE_USER=webapi_readonly
REMOTE_PASSWORD=webapi_secure_pass

# ===== FOREIGN DATA WRAPPER CONFIG =====
FOREIGN_SERVER_NAME=webapi_server
FOREIGN_SCHEMA=public
LOCAL_SCHEMA=api_data

# Import specific tables
TABLES_TO_IMPORT=users,api_keys

# ===== SSL CONFIGURATION =====
USE_SSL=true
SSL_MODE=verify-full
SSL_CERT_PATH=/etc/ssl/certs/client-cert.pem
SSL_KEY_PATH=/etc/ssl/private/client-key.pem
SSL_ROOT_CERT_PATH=/etc/ssl/certs/ca-cert.pem

# ===== PERFORMANCE TUNING =====
BATCH_SIZE=500
FETCH_SIZE=5000
ENABLE_PARALLEL=false

# ===== USER MAPPING =====
MAP_PUBLIC=false
LOCAL_USER_FOR_MAPPING=subscription_admin

# ===== ADVANCED OPTIONS =====
USE_REMOTE_ESTIMATE=true
```

## Step 2: Prepare Remote Database (subscription_db)

Create a read-only user for webapi_db to use:

```sql
-- Connect to subscription_db
\c subscription_db

-- Create read-only role
CREATE ROLE subscription_readonly WITH LOGIN PASSWORD 'subscription_secure_pass';

-- Grant schema usage
GRANT USAGE ON SCHEMA public TO subscription_readonly;

-- Grant SELECT on specific tables
GRANT SELECT ON subscriptions TO subscription_readonly;
GRANT SELECT ON plans TO subscription_readonly;
GRANT SELECT ON payment_methods TO subscription_readonly;
GRANT SELECT ON invoices TO subscription_readonly;

-- Grant SELECT on sequences if needed for INSERT operations
-- GRANT SELECT ON ALL SEQUENCES IN SCHEMA public TO subscription_readonly;

-- If you need write access (use with caution)
-- GRANT INSERT, UPDATE, DELETE ON subscriptions TO subscription_readonly;

-- Verify permissions
SELECT 
    table_schema,
    table_name,
    privilege_type
FROM information_schema.table_privileges 
WHERE grantee = 'subscription_readonly'
ORDER BY table_name, privilege_type;
```

## Step 3: Execute Setup Script

```bash
# Make script executable
chmod +x setup_postgres_fdw.sh

# Test connections first
./setup_postgres_fdw.sh -c fdw_webapi_to_subscription.conf --test-only

# Run the setup
./setup_postgres_fdw.sh -c fdw_webapi_to_subscription.conf

# Check the logs
tail -f postgres_fdw_setup.log
```

## Step 4: Verify Setup

Connect to webapi_db and verify:

```sql
-- Connect to webapi_db
\c webapi_db

-- List foreign tables
SELECT 
    foreign_table_schema,
    foreign_table_name,
    foreign_server_name
FROM information_schema.foreign_tables
ORDER BY foreign_table_name;

-- Check foreign server
SELECT 
    srvname,
    srvoptions
FROM pg_foreign_server;

-- Check user mappings
SELECT 
    um.umuser::regrole AS local_user,
    srv.srvname AS server_name,
    um.umoptions AS remote_credentials
FROM pg_user_mapping um
JOIN pg_foreign_server srv ON um.umserver = srv.oid;

-- Test a simple query
SELECT COUNT(*) FROM sub_data.subscriptions;

-- Test with filters (should push down to remote)
EXPLAIN (VERBOSE, COSTS)
SELECT * FROM sub_data.subscriptions 
WHERE status = 'active' 
AND created_at > CURRENT_DATE - INTERVAL '30 days';
```

## Step 5: Practical Usage Examples

### Example 1: User Subscription Status API

```sql
-- Get user with their active subscription details
SELECT 
    u.user_id,
    u.email,
    u.username,
    s.subscription_id,
    s.status,
    p.plan_name,
    p.price,
    s.current_period_end
FROM users u
LEFT JOIN sub_data.subscriptions s ON u.user_id = s.user_id
LEFT JOIN sub_data.plans p ON s.plan_id = p.plan_id
WHERE u.user_id = 12345
AND s.status = 'active';
```

### Example 2: API Access Control

```sql
-- Check if user has valid subscription for API access
CREATE OR REPLACE FUNCTION check_api_access(p_user_id INTEGER)
RETURNS BOOLEAN AS $$
DECLARE
    has_access BOOLEAN;
BEGIN
    SELECT EXISTS (
        SELECT 1 
        FROM sub_data.subscriptions s
        JOIN sub_data.plans p ON s.plan_id = p.plan_id
        WHERE s.user_id = p_user_id
        AND s.status = 'active'
        AND s.current_period_end > CURRENT_TIMESTAMP
        AND p.api_access = true
    ) INTO has_access;
    
    RETURN has_access;
END;
$$ LANGUAGE plpgsql;

-- Usage
SELECT check_api_access(12345);
```

### Example 3: Subscription Analytics View

```sql
-- Create a materialized view for dashboard
CREATE MATERIALIZED VIEW subscription_summary AS
SELECT 
    p.plan_name,
    COUNT(*) as total_subscriptions,
    COUNT(*) FILTER (WHERE s.status = 'active') as active_count,
    COUNT(*) FILTER (WHERE s.status = 'cancelled') as cancelled_count,
    SUM(p.price) FILTER (WHERE s.status = 'active') as monthly_revenue
FROM sub_data.subscriptions s
JOIN sub_data.plans p ON s.plan_id = p.plan_id
GROUP BY p.plan_id, p.plan_name;

-- Refresh periodically (via cron or pg_cron)
REFRESH MATERIALIZED VIEW subscription_summary;

-- Query the cached summary
SELECT * FROM subscription_summary ORDER BY monthly_revenue DESC;
```

### Example 4: Join Local and Remote Data

```sql
-- Get users with failed payments in last 7 days
SELECT 
    u.user_id,
    u.email,
    u.username,
    s.subscription_id,
    i.amount,
    i.status as invoice_status,
    i.created_at as failed_at
FROM users u
JOIN sub_data.subscriptions s ON u.user_id = s.user_id
JOIN sub_data.invoices i ON s.subscription_id = i.subscription_id
WHERE i.status = 'failed'
AND i.created_at > CURRENT_TIMESTAMP - INTERVAL '7 days'
ORDER BY i.created_at DESC;
```

### Example 5: Aggregation with Pushdown

```sql
-- Count active subscriptions by plan (aggregation pushed to remote)
EXPLAIN (ANALYZE, VERBOSE)
SELECT 
    plan_id,
    COUNT(*) as subscriber_count
FROM sub_data.subscriptions
WHERE status = 'active'
GROUP BY plan_id
HAVING COUNT(*) > 10;

-- The EXPLAIN should show aggregation happening remotely
```

## Step 6: Performance Optimization

### Create Indexes on Remote Tables

```sql
-- On subscription_db
\c subscription_db

-- Index for common filters
CREATE INDEX IF NOT EXISTS idx_subscriptions_user_status 
ON subscriptions(user_id, status);

CREATE INDEX IF NOT EXISTS idx_subscriptions_status_period 
ON subscriptions(status, current_period_end);

CREATE INDEX IF NOT EXISTS idx_invoices_subscription_status 
ON invoices(subscription_id, status);

-- Analyze tables for query planning
ANALYZE subscriptions;
ANALYZE plans;
ANALYZE invoices;
```

### Optimize Foreign Table Settings

```sql
-- On webapi_db
\c webapi_db

-- Adjust fetch size for specific tables
ALTER FOREIGN TABLE sub_data.subscriptions 
OPTIONS (SET fetch_size '10000');

-- Enable parallel workers for large scans
ALTER FOREIGN TABLE sub_data.invoices 
OPTIONS (SET parallel_workers '4');

-- Analyze foreign tables
ANALYZE sub_data.subscriptions;
ANALYZE sub_data.plans;
```

### Create Materialized Views for Heavy Queries

```sql
-- Cache expensive joins
CREATE MATERIALIZED VIEW active_user_subscriptions AS
SELECT 
    u.user_id,
    u.email,
    s.subscription_id,
    s.status,
    p.plan_name,
    p.price,
    s.current_period_end
FROM users u
JOIN sub_data.subscriptions s ON u.user_id = s.user_id
JOIN sub_data.plans p ON s.plan_id = p.plan_id
WHERE s.status = 'active';

CREATE INDEX idx_active_subs_user ON active_user_subscriptions(user_id);

-- Refresh every hour via pg_cron
SELECT cron.schedule('refresh-subscriptions', '0 * * * *', 
    'REFRESH MATERIALIZED VIEW active_user_subscriptions');
```

## Step 7: Monitoring and Maintenance

### Monitor Foreign Table Performance

```sql
-- Check query performance
SELECT 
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

-- Check active foreign queries
SELECT 
    pid,
    usename,
    application_name,
    state,
    query_start,
    state_change,
    query
FROM pg_stat_activity
WHERE query LIKE '%sub_data%'
AND state = 'active';
```

### Regular Maintenance Script

Create `maintain_fdw.sh`:

```bash
#!/bin/bash

echo "Starting FDW maintenance..."

# Analyze foreign tables
psql -h localhost -U webapi_admin -d webapi_db << EOF
ANALYZE sub_data.subscriptions;
ANALYZE sub_data.plans;
ANALYZE sub_data.payment_methods;
ANALYZE sub_data.invoices;

-- Refresh materialized views
REFRESH MATERIALIZED VIEW CONCURRENTLY subscription_summary;
REFRESH MATERIALIZED VIEW CONCURRENTLY active_user_subscriptions;

-- Vacuum local tables
VACUUM ANALYZE users;
VACUUM ANALYZE api_keys;
EOF

echo "Maintenance completed at $(date)"
```

## Security Checklist

- ✅ Use SSL/TLS for all connections
- ✅ Create dedicated read-only users for foreign access
- ✅ Store passwords in `.pgpass` file instead of configuration
- ✅ Use `verify-full` SSL mode for production
- ✅ Grant minimal required permissions
- ✅ Monitor access logs for unusual patterns
- ✅ Rotate credentials regularly
- ✅ Use network firewalls between databases
- ✅ Consider VPN for database-to-database traffic
- ✅ Audit foreign table access regularly

## Troubleshooting

### Connection Issues

```sql
-- Test connection manually
\c webapi_db
SELECT * FROM pg_foreign_server;

-- Test remote connectivity
\! psql -h subscription-db.internal.company.com -U subscription_readonly -d subscription_db -c "SELECT 1"
```

### Permission Errors

```sql
-- On subscription_db, verify grants
SELECT 
    grantee,
    table_schema,
    table_name,
    privilege_type
FROM information_schema.table_privileges
WHERE grantee = 'subscription_readonly'
ORDER BY table_name;
```

### Performance Problems

```sql
-- Check if queries are being pushed down
EXPLAIN (VERBOSE, COSTS)
SELECT * FROM sub_data.subscriptions WHERE status = 'active';

-- Look for "Foreign Scan" with pushed down WHERE clause
-- If not pushing down, check data types and operators
```

### SSL Certificate Issues

```bash
# Verify certificate files
ls -la /etc/ssl/certs/client-cert.pem
ls -la /etc/ssl/private/client-key.pem
ls -la /etc/ssl/certs/ca-cert.pem

# Test SSL connection manually
psql "host=subscription-db.internal.company.com port=5432 dbname=subscription_db user=subscription_readonly sslmode=verify-full sslcert=/etc/ssl/certs/client-cert.pem sslkey=/etc/ssl/private/client-key.pem sslrootcert=/etc/ssl/certs/ca-cert.pem"
```

## Cleanup (If Needed)

```sql
-- On webapi_db
\c webapi_db

-- Drop foreign tables
DROP SCHEMA IF EXISTS sub_data CASCADE;

-- Drop user mapping
DROP USER MAPPING IF EXISTS FOR webapi_admin SERVER subscription_server;

-- Drop foreign server
DROP SERVER IF EXISTS subscription_server CASCADE;

-- Drop extension (if no longer needed)
DROP EXTENSION IF EXISTS postgres_fdw CASCADE;
```