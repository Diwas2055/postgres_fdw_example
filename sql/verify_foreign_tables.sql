-- verify_foreign_tables.sql
-- Checks that the imported foreign tables from subscription_db are visible and queryable.

\echo 'Listing foreign tables available in sub_data schema'
SELECT 
    foreign_table_schema,
    foreign_table_name,
    foreign_server_name
FROM information_schema.foreign_tables
WHERE foreign_table_schema = 'sub_data'
ORDER BY foreign_table_name;

\echo 'Validating server and user mapping options'
SELECT srvname, srvoptions FROM pg_foreign_server;
SELECT umuser::regrole AS local_user, srvname FROM pg_user_mapping
JOIN pg_foreign_server ON pg_user_mapping.umserver = pg_foreign_server.oid;

\echo 'Sample counts from each foreign table'
SELECT 'subscriptions' AS table_name, COUNT(*) FROM sub_data.subscriptions
UNION ALL
SELECT 'plans', COUNT(*) FROM sub_data.plans
UNION ALL
SELECT 'payment_methods', COUNT(*) FROM sub_data.payment_methods
UNION ALL
SELECT 'invoices', COUNT(*) FROM sub_data.invoices;
