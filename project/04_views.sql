-- Задание 4. Аналитические представления (VIEW) и материализованная витрина (MATERIALIZED VIEW)

-- 1. Обычное представление: Каталог активных товаров с информацией о магазине, категории и рейтинге
CREATE OR REPLACE VIEW v_active_products_catalog AS
SELECT
    p.id AS product_id,
    p.name AS product_name,
    p.price,
    p.quantity AS stock_quantity,
    p.attributes,
    c.id AS category_id,
    c.name AS category_name,
    s.id AS seller_id,
    s.store_name,
    COALESCE(ROUND(AVG(pr.rating) FILTER (WHERE pr.status = 'published'), 2), 0) AS avg_rating,
    COUNT(pr.id) FILTER (WHERE pr.status = 'published') AS reviews_count
FROM products p
         JOIN categories c ON p.category_id = c.id
         JOIN sellers s ON p.seller_id = s.id
         LEFT JOIN product_review pr ON pr.product_id = p.id
WHERE p.is_active = TRUE
GROUP BY p.id, p.name, p.price, p.quantity, p.attributes, c.id, c.name, s.id, s.store_name;

-- 2. Обычное представление: Сводная аналитика продаж по магазинам (без учёта отменённых заказов)
CREATE OR REPLACE VIEW v_seller_sales_summary AS
SELECT
    s.id AS seller_id,
    s.store_name,
    COUNT(DISTINCT o.id) AS total_orders,
    COALESCE(SUM(oi.quantity) FILTER (WHERE o.id IS NOT NULL), 0) AS total_units_sold,
    COALESCE(SUM(oi.quantity * oi.unit_price) FILTER (WHERE o.id IS NOT NULL), 0.00) AS total_revenue
FROM sellers s
         LEFT JOIN products p ON p.seller_id = s.id
         LEFT JOIN order_items oi ON oi.product_id = p.id
         LEFT JOIN orders o ON o.id = oi.order_id
    AND o.created_at = oi.order_created_at
    AND o.status <> 'cancelled'
GROUP BY s.id, s.store_name;

-- 3. Материализованное представление (Бонус п. 2.7.2): Топ продаж за последние 7 дней
CREATE MATERIALIZED VIEW IF NOT EXISTS mv_weekly_top_products AS
SELECT
    p.id AS product_id,
    p.name AS product_name,
    s.store_name,
    c.name AS category_name,
    SUM(oi.quantity) AS weekly_units_sold,
    SUM(oi.quantity * oi.unit_price) AS weekly_revenue
FROM order_items oi
         JOIN orders o ON o.id = oi.order_id AND o.created_at = oi.order_created_at
         JOIN products p ON p.id = oi.product_id
         JOIN sellers s ON s.id = p.seller_id
         JOIN categories c ON c.id = p.category_id
WHERE o.status <> 'cancelled'
  AND o.created_at >= now() - INTERVAL '7 days'
GROUP BY p.id, p.name, s.store_name, c.name
WITH DATA;

-- Уникальный индекс обязателен для конкурентного обновления (CONCURRENTLY) без блокировки читателей
CREATE UNIQUE INDEX IF NOT EXISTS idx_mv_weekly_top_products_pk
    ON mv_weekly_top_products (product_id);

-- 4. Триггерная функция и триггеры для автоматического обновления материализованной витрины
CREATE OR REPLACE FUNCTION refresh_mv_weekly_top_products()
    RETURNS TRIGGER AS $$
BEGIN
    REFRESH MATERIALIZED VIEW CONCURRENTLY mv_weekly_top_products;
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

-- Триггер уровня оператора (FOR EACH STATEMENT), чтобы при массовой вставке позиций витрина обновлялась один раз
CREATE OR REPLACE TRIGGER trg_refresh_mv_on_order_items
    AFTER INSERT OR UPDATE OR DELETE ON order_items
    FOR EACH STATEMENT
EXECUTE FUNCTION refresh_mv_weekly_top_products();

CREATE OR REPLACE TRIGGER trg_refresh_mv_on_orders_status
    AFTER UPDATE OF status ON orders
    FOR EACH STATEMENT
EXECUTE FUNCTION refresh_mv_weekly_top_products();
