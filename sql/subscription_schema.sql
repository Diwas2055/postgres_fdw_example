-- subscription_schema.sql
-- Creates sample tables inside subscription_db for the FDW demo.

CREATE SCHEMA IF NOT EXISTS public;
SET search_path TO public;

CREATE TABLE IF NOT EXISTS plans (
    plan_id SERIAL PRIMARY KEY,
    plan_name TEXT NOT NULL,
    price NUMERIC(10,2) NOT NULL,
    api_access BOOLEAN DEFAULT false,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS subscriptions (
    subscription_id SERIAL PRIMARY KEY,
    user_id INTEGER NOT NULL,
    plan_id INTEGER NOT NULL REFERENCES plans(plan_id),
    status TEXT NOT NULL,
    current_period_end TIMESTAMPTZ NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS payment_methods (
    payment_method_id SERIAL PRIMARY KEY,
    user_id INTEGER NOT NULL,
    brand TEXT NOT NULL,
    last4 CHAR(4) NOT NULL,
    exp_month SMALLINT NOT NULL,
    exp_year SMALLINT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS invoices (
    invoice_id SERIAL PRIMARY KEY,
    subscription_id INTEGER NOT NULL REFERENCES subscriptions(subscription_id),
    amount NUMERIC(10,2) NOT NULL,
    status TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Sample seed data
INSERT INTO plans (plan_name, price, api_access) VALUES
    ('Starter', 19.00, true),
    ('Pro', 49.00, true),
    ('Enterprise', 199.00, true)
ON CONFLICT DO NOTHING;

INSERT INTO subscriptions (user_id, plan_id, status, current_period_end)
VALUES
    (101, 1, 'active', NOW() + INTERVAL '20 days'),
    (102, 2, 'active', NOW() + INTERVAL '10 days'),
    (103, 3, 'cancelled', NOW() - INTERVAL '5 days')
ON CONFLICT DO NOTHING;

INSERT INTO payment_methods (user_id, brand, last4, exp_month, exp_year)
VALUES
    (101, 'visa', '4242', 12, date_part('year', NOW())::INT + 1),
    (102, 'mastercard', '4444', 8, date_part('year', NOW())::INT + 2)
ON CONFLICT DO NOTHING;

INSERT INTO invoices (subscription_id, amount, status)
VALUES
    (1, 19.00, 'paid'),
    (2, 49.00, 'paid'),
    (3, 199.00, 'failed')
ON CONFLICT DO NOTHING;
