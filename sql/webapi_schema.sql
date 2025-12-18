-- webapi_schema.sql
-- Local schema (webapi_db) that will join with foreign subscription data.

CREATE SCHEMA IF NOT EXISTS public;
SET search_path TO public;

CREATE TABLE IF NOT EXISTS users (
    user_id SERIAL PRIMARY KEY,
    email TEXT NOT NULL UNIQUE,
    username TEXT NOT NULL UNIQUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS api_keys (
    api_key_id SERIAL PRIMARY KEY,
    user_id INTEGER NOT NULL REFERENCES users(user_id),
    token TEXT NOT NULL UNIQUE,
    expires_at TIMESTAMPTZ NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS sessions (
    session_id SERIAL PRIMARY KEY,
    user_id INTEGER NOT NULL REFERENCES users(user_id),
    user_agent TEXT,
    ip_address INET,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

INSERT INTO users (email, username)
VALUES
    ('alice@example.com', 'alice'),
    ('bob@example.com', 'bob'),
    ('carol@example.com', 'carol')
ON CONFLICT DO NOTHING;

INSERT INTO api_keys (user_id, token, expires_at)
VALUES
    (1, 'alice-token', NOW() + INTERVAL '30 days'),
    (2, 'bob-token', NOW() + INTERVAL '5 days')
ON CONFLICT DO NOTHING;

INSERT INTO sessions (user_id, user_agent, ip_address)
VALUES
    (1, 'curl/8.4.0', '192.168.1.10'),
    (2, 'PostmanRuntime/7.34.0', '192.168.1.11')
ON CONFLICT DO NOTHING;
