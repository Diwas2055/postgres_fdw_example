-- materialized_views.sql
-- Provides reusable materialized views for common subscription analytics queries.

CREATE MATERIALIZED VIEW IF NOT EXISTS subscription_summary AS
SELECT 
    p.plan_name,
    COUNT(*) FILTER (WHERE s.status = 'active') AS active_count,
    COUNT(*) FILTER (WHERE s.status = 'cancelled') AS cancelled_count,
    SUM(p.price) FILTER (WHERE s.status = 'active') AS monthly_revenue
FROM sub_data.subscriptions s
JOIN sub_data.plans p ON s.plan_id = p.plan_id
GROUP BY p.plan_name;

CREATE MATERIALIZED VIEW IF NOT EXISTS active_user_subscriptions AS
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

CREATE INDEX IF NOT EXISTS idx_active_user_subscriptions_user_id
ON active_user_subscriptions(user_id);
