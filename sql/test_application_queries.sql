-- test_application_queries.sql
-- Runs sample queries that mirror typical application access patterns.

\echo 'Testing user subscription lookup query'
SELECT 
    u.user_id,
    u.email,
    s.subscription_id,
    s.status,
    p.plan_name,
    s.current_period_end
FROM users u
LEFT JOIN sub_data.subscriptions s ON u.user_id = s.user_id
LEFT JOIN sub_data.plans p ON s.plan_id = p.plan_id
ORDER BY u.user_id
LIMIT 5;

\echo 'Testing API access function substitute query'
SELECT 
    u.user_id,
    EXISTS (
        SELECT 1
        FROM sub_data.subscriptions s
        JOIN sub_data.plans p ON s.plan_id = p.plan_id
        WHERE s.user_id = u.user_id
          AND s.status = 'active'
          AND s.current_period_end > CURRENT_TIMESTAMP
          AND p.api_access = true
    ) AS has_api_access
FROM users u
ORDER BY u.user_id;

\echo 'Testing invoice failure report query'
SELECT 
    u.email,
    i.invoice_id,
    i.amount,
    i.status,
    i.created_at
FROM users u
JOIN sub_data.subscriptions s ON u.user_id = s.user_id
JOIN sub_data.invoices i ON s.subscription_id = i.subscription_id
WHERE i.status = 'failed'
ORDER BY i.created_at DESC
LIMIT 10;
