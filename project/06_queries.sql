-- Задание 6. Аналитические и прикладные SQL-запросы (раздел 2.6 ТЗ)

-- 1. Многотабличный JOIN (4 таблицы): Детализация доставленных заказов с покупателем и грузовиком
SELECT
    o.id AS order_id,
    o.created_at AS order_date,
    u.name AS buyer_name,
    u.email AS buyer_email,
    p.amount AS paid_amount,
    p.method AS payment_method,
    t.truck_number,
    t.model AS truck_model
FROM orders o
         JOIN users u ON u.id = o.user_id
         JOIN payment p ON p.order_id = o.id AND p.order_created_at = o.created_at
         JOIN delivery d ON d.order_id = o.id AND d.order_created_at = o.created_at
         JOIN truck t ON t.id = d.truck_id
WHERE o.status = 'delivered'
ORDER BY o.created_at DESC
LIMIT 20;

-- 2. Агрегация и GROUP BY / HAVING: Магазины с выручкой выше 500 000 руб. и средним чеком
SELECT
    s.id AS seller_id,
    s.store_name,
    COUNT(DISTINCT o.id) AS orders_count,
    SUM(oi.quantity) AS units_sold,
    SUM(oi.quantity * oi.unit_price) AS total_revenue,
    ROUND(SUM(oi.quantity * oi.unit_price) / COUNT(DISTINCT o.id), 2) AS avg_order_value
FROM sellers s
         JOIN products pr ON pr.seller_id = s.id
         JOIN order_items oi ON oi.product_id = pr.id
         JOIN orders o ON o.id = oi.order_id AND o.created_at = oi.order_created_at
WHERE o.status <> 'cancelled'
GROUP BY s.id, s.store_name
HAVING SUM(oi.quantity * oi.unit_price) > 500000
ORDER BY total_revenue DESC;

-- 3. Подзапросы (EXISTS и скалярный): Активные товары дороже средней цены по своей категории, которые ни разу не заказывали
SELECT
    p.id,
    p.name,
    c.name AS category_name,
    p.price
FROM products p
         JOIN categories c ON c.id = p.category_id
WHERE p.is_active = TRUE
  AND p.price > (
    SELECT AVG(p2.price)
    FROM products p2
    WHERE p2.category_id = p.category_id
)
  AND NOT EXISTS (
    SELECT 1
    FROM order_items oi
    WHERE oi.product_id = p.id
)
ORDER BY p.price DESC
LIMIT 20;

-- 4. Рекурсивный CTE (WITH RECURSIVE): Построение полного пути дерева категорий и подсчёт товаров в них
WITH RECURSIVE category_tree AS (
    SELECT
        id,
        parent_id,
        name,
        name::text AS full_path,
        1 AS level
    FROM categories
    WHERE parent_id IS NULL

    UNION ALL

    SELECT
        c.id,
        c.parent_id,
        c.name,
        (ct.full_path || ' -> ' || c.name)::text AS full_path,
        ct.level + 1 AS level
    FROM categories c
             JOIN category_tree ct ON c.parent_id = ct.id
)
SELECT
    ct.id,
    ct.level,
    ct.full_path,
    COUNT(p.id) AS products_count
FROM category_tree ct
         LEFT JOIN products p ON p.category_id = ct.id
GROUP BY ct.id, ct.level, ct.full_path
ORDER BY ct.full_path;

-- 5. Оконные функции (RANK, SUM OVER, LAG): динамика выручки за все месяцы 2026 года, включая месяцы без продаж
WITH months AS (
    SELECT generate_series(
        TIMESTAMPTZ '2026-01-01 00:00:00+00',
        TIMESTAMPTZ '2026-12-01 00:00:00+00',
        INTERVAL '1 month'
    ) AS sales_month
), monthly_sales AS (
    SELECT
        m.sales_month,
        COALESCE(SUM(oi.quantity * oi.unit_price), 0)::numeric(16, 2) AS monthly_revenue
    FROM months m
    LEFT JOIN orders o
        ON o.created_at >= m.sales_month
       AND o.created_at < m.sales_month + INTERVAL '1 month'
       AND o.status <> 'cancelled'
    LEFT JOIN order_items oi
        ON oi.order_id = o.id
       AND oi.order_created_at = o.created_at
    GROUP BY m.sales_month
), monthly_comparison AS (
    SELECT
        sales_month,
        monthly_revenue,
        RANK() OVER (ORDER BY monthly_revenue DESC) AS revenue_rank,
        SUM(monthly_revenue) OVER (ORDER BY sales_month) AS cumulative_revenue,
        LAG(monthly_revenue) OVER (ORDER BY sales_month) AS prev_month_revenue
    FROM monthly_sales
)
SELECT
    TO_CHAR(sales_month, 'YYYY-MM') AS month,
    monthly_revenue,
    revenue_rank,
    cumulative_revenue,
    prev_month_revenue,
    ROUND(
        (monthly_revenue - prev_month_revenue)
            / NULLIF(prev_month_revenue, 0) * 100,
        2
    ) AS mom_growth_pct
FROM monthly_comparison
ORDER BY sales_month;

-- 6. Оконные функции (DENSE_RANK PARTITION BY): Топ-3 самых продаваемых товара в каждой категории
WITH product_sales AS (
    SELECT
        c.name AS category_name,
        p.id AS product_id,
        p.name AS product_name,
        SUM(oi.quantity) AS total_sold,
        DENSE_RANK() OVER (
            PARTITION BY c.id
            ORDER BY SUM(oi.quantity) DESC
            ) AS rank_in_category
    FROM products p
             JOIN categories c ON c.id = p.category_id
             JOIN order_items oi ON oi.product_id = p.id
             JOIN orders o ON o.id = oi.order_id AND o.created_at = oi.order_created_at
    WHERE o.status <> 'cancelled'
    GROUP BY c.id, c.name, p.id, p.name
)
SELECT
    category_name,
    rank_in_category,
    product_id,
    product_name,
    total_sold
FROM product_sales
WHERE rank_in_category <= 3
ORDER BY category_name, rank_in_category;

-- 7. Работа с JSONB (операторы @>, ->> и агрегация по характеристикам): Аналитика по брендам и фильтрация по цвету
SELECT
    attributes ->> 'brand' AS brand,
    COUNT(*) AS total_products,
    COUNT(*) FILTER (WHERE attributes @> '{"color": "black"}') AS black_items_count,
    ROUND(AVG(price), 2) AS avg_price,
    ROUND(AVG((attributes ->> 'warranty_months')::int), 1) AS avg_warranty_months
FROM products
WHERE is_active = TRUE
  AND attributes ? 'brand'
GROUP BY attributes ->> 'brand'
ORDER BY total_products DESC;

-- 8. Запрос к системному каталогу PostgreSQL: Проверка размеров секций партиционированной таблицы orders и таблиц БД
SELECT
    c.relname AS table_or_partition_name,
    CASE c.relkind
        WHEN 'p' THEN 'Partitioned Table'
        WHEN 'r' THEN 'Table / Partition'
        END AS object_type,
    pg_size_pretty(pg_total_relation_size(c.oid)) AS total_size,
    c.reltuples::bigint AS estimated_rows
FROM pg_class c
         JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public'
  AND c.relkind IN ('r', 'p')
ORDER BY pg_total_relation_size(c.oid) DESC;

-- 9. Выборка из обычного представления: Топ-10 товаров каталога с лучшим рейтингом
SELECT
    product_id,
    product_name,
    category_name,
    store_name,
    price,
    avg_rating,
    reviews_count
FROM v_active_products_catalog
WHERE reviews_count >= 2
ORDER BY avg_rating DESC, reviews_count DESC
LIMIT 10;

-- 10. Выборка из материализованного представления (витрины): Топ-10 товаров по выручке за последние 7 дней
SELECT
    product_id,
    product_name,
    store_name,
    category_name,
    weekly_units_sold,
    weekly_revenue
FROM mv_weekly_top_products
ORDER BY weekly_revenue DESC
LIMIT 10;

-- Запрос к системным представлениям pg_tables и pg_views: список всех таблиц и представлений схемы public
SELECT schemaname, tablename AS object_name, 'TABLE' AS object_type
FROM pg_tables
WHERE schemaname = 'public'
UNION ALL
SELECT schemaname, viewname AS object_name, 'VIEW' AS object_type
FROM pg_views
WHERE schemaname = 'public'
UNION ALL
SELECT schemaname, matviewname AS object_name, 'MATERIALIZED VIEW' AS object_type
FROM pg_matviews
WHERE schemaname = 'public'
ORDER BY object_type, object_name;
