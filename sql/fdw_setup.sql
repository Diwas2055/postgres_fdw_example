-- fdw_setup.sql
-- Configures postgres_fdw in webapi_db to read from subscription_db.

CREATE EXTENSION IF NOT EXISTS postgres_fdw;

DROP SERVER IF EXISTS subscription_server CASCADE;

CREATE SERVER subscription_server
  FOREIGN DATA WRAPPER postgres_fdw
  OPTIONS (
    host 'localhost',
    port '5432',
    dbname 'subscription_db'
  );

CREATE USER MAPPING IF NOT EXISTS FOR webapi_admin
  SERVER subscription_server
  OPTIONS (
    user 'subscription_readonly',
    password 'subscription_secure_pass'
  );

DROP SCHEMA IF EXISTS sub_data CASCADE;
CREATE SCHEMA sub_data;

IMPORT FOREIGN SCHEMA public
  LIMIT TO (subscriptions, plans, payment_methods, invoices)
  FROM SERVER subscription_server
  INTO sub_data;

ALTER FOREIGN TABLE sub_data.subscriptions OPTIONS (add fetch_size '5000');
ALTER FOREIGN TABLE sub_data.invoices OPTIONS (add parallel_workers '2');
