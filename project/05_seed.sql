-- Задание 5. Генерация согласованных синтетических данных (1000+ записей)

-- 1. Пользователи (200 покупателей, 45 продавцов, 5 администраторов)
INSERT INTO users (name, email, phone, role, created_at)
SELECT
    'User_' || g,
    'user_' || g || '@example.test',
    '+7900' || LPAD(g::text, 7, '0'),
    CASE
        WHEN g <= 200 THEN 'buyer'::user_role
        WHEN g <= 245 THEN 'seller'::user_role
        ELSE 'administrator'::user_role
        END,
    now() - (random() * INTERVAL '400 days')
FROM generate_series(1, 250) AS g;

-- 2. Магазины (строго для пользователей с role = 'seller', id от 201 до 245)
INSERT INTO sellers (user_id, store_name, description, created_at)
SELECT
    u.id,
    'Магазин #' || row_number() OVER (ORDER BY u.id),
    'Официальный синтетический магазин продавца ' || u.name,
    u.created_at + INTERVAL '1 hour'
FROM users u
WHERE u.role = 'seller';

-- 3. Иерархия категорий (корневые и дочерние)
INSERT INTO categories (parent_id, name) VALUES
                                             (NULL, 'Электроника'),
                                             (NULL, 'Одежда и обувь'),
                                             (NULL, 'Дом и сад');

INSERT INTO categories (parent_id, name) VALUES
                                             ((SELECT id FROM categories WHERE name = 'Электроника'), 'Смартфоны и гаджеты'),
                                             ((SELECT id FROM categories WHERE name = 'Электроника'), 'Ноутбуки и ПК'),
                                             ((SELECT id FROM categories WHERE name = 'Электроника'), 'Аудиотехника'),
                                             ((SELECT id FROM categories WHERE name = 'Электроника'), 'Аксессуары для электроники'),
                                             ((SELECT id FROM categories WHERE name = 'Одежда и обувь'), 'Мужская одежда'),
                                             ((SELECT id FROM categories WHERE name = 'Одежда и обувь'), 'Женская одежда'),
                                             ((SELECT id FROM categories WHERE name = 'Одежда и обувь'), 'Спортивная обувь'),
                                             ((SELECT id FROM categories WHERE name = 'Одежда и обувь'), 'Зимняя верхняя одежда'),
                                             ((SELECT id FROM categories WHERE name = 'Дом и сад'), 'Мебель'),
                                             ((SELECT id FROM categories WHERE name = 'Дом и сад'), 'Кухонная техника'),
                                             ((SELECT id FROM categories WHERE name = 'Дом и сад'), 'Освещение'),
                                             ((SELECT id FROM categories WHERE name = 'Дом и сад'), 'Садовый инвентарь');

-- 4. Товары (1000 позиций с JSONB-атрибутами и запасом на складе от 500 до 1000 шт.)
INSERT INTO products (seller_id, category_id, name, price, quantity, attributes, is_active, created_at)
SELECT
    (SELECT id FROM sellers ORDER BY random() + (g * 0) LIMIT 1),
    (SELECT id FROM categories WHERE parent_id IS NOT NULL ORDER BY random() + (g * 0) LIMIT 1),
    'Товар артикул-' || LPAD(g::text, 5, '0'),
    ROUND((150 + random() * 49850)::numeric, 2),
    500 + floor(random() * 501)::int,
    jsonb_build_object(
            'brand', (ARRAY['TechNova', 'NordStyle', 'HomeComfort', 'EcoLine', 'UrbanGear'])[1 + floor(random() * 5)::int],
            'color', (ARRAY['black', 'white', 'silver', 'blue', 'gray', 'red'])[1 + floor(random() * 6)::int],
            'warranty_months', (ARRAY[6, 12, 24, 36])[1 + floor(random() * 4)::int],
            'weight_g', 100 + floor(random() * 4900)::int
    ),
    (g % 7 <> 0), -- ~85% активных товаров, каждый 7-й неактивен
    now() - (random() * INTERVAL '365 days')
FROM generate_series(1, 1000) AS g;

-- 5. Корзины для покупателей и наполнение корзин (первые 80 покупателей)
INSERT INTO basket (user_id)
SELECT id FROM users WHERE role = 'buyer' AND id <= 80;

INSERT INTO basket_items (basket_id, product_id, quantity)
SELECT DISTINCT ON (b.id, p.id)
    b.id,
    p.id,
    1 + floor(random() * 3)::int
FROM basket b
         CROSS JOIN LATERAL (
    SELECT id FROM products WHERE is_active = TRUE ORDER BY random() + (b.id * 0) LIMIT 3
    ) p;

-- 6. Грузовики доставки
INSERT INTO truck (truck_number, model)
SELECT
    'A' || LPAD(g::text, 3, '0') || 'BC77',
    (ARRAY['GAZelle NEXT', 'Ford Transit', 'Mercedes Sprinter', 'Hyundai HD78'])[1 + (g % 4)]
FROM generate_series(1, 10) AS g;

-- 7. Заказы (1200 заказов: часть за 2025 год, часть за 2026, 150 заказов за последние 7 дней для витрины)
INSERT INTO orders (user_id, status, address, created_at)
SELECT
    (SELECT id FROM users WHERE role = 'buyer' ORDER BY random() + (g * 0) LIMIT 1),
    (ARRAY['created', 'paid', 'in_delivery', 'delivered', 'cancelled'])[1 + floor(random() * 5)::int]::order_status,
    'г. Москва, ул. Тестовая, д. ' || (1 + floor(random() * 150)::int) || ', кв. ' || (1 + floor(random() * 300)::int),
    CASE
        WHEN g <= 150 THEN now() - (random() * INTERVAL '6 days') -- свежие заказы для mv_weekly_top_products
        WHEN g <= 800 THEN '2026-01-01 00:00:00+00'::timestamptz + (random() * INTERVAL '350 days')
        ELSE '2025-01-01 00:00:00+00'::timestamptz + (random() * INTERVAL '360 days')
        END
FROM generate_series(1, 1200) AS g;

-- 8. Позиции заказов (по 2-3 активных товара в каждый незакрытый заказ; отменённые заказы не содержат позиций)
INSERT INTO order_items (order_id, order_created_at, product_id, quantity, unit_price)
SELECT
    o.id,
    o.created_at,
    p.id,
    1 + floor(random() * 3)::int,
    p.price
FROM orders o
         CROSS JOIN LATERAL (
    SELECT id, price
    FROM products
    WHERE is_active = TRUE
    ORDER BY random() + (o.id * 0)
    LIMIT (2 + (o.id % 2))
    ) p
WHERE o.status <> 'cancelled';

-- 9. Платежи (для каждого заказа на точную сумму его позиций)
INSERT INTO payment (order_id, order_created_at, amount, method, paid, created_at)
SELECT
    o.id,
    o.created_at,
    COALESCE(SUM(oi.quantity * oi.unit_price), 100.00),
    CASE WHEN o.id % 3 = 0 THEN 'cash'::paid_method ELSE 'card'::paid_method END,
    (o.status IN ('paid', 'in_delivery', 'delivered')),
    o.created_at + INTERVAL '5 minutes'
FROM orders o
         JOIN order_items oi ON oi.order_id = o.id AND oi.order_created_at = o.created_at
GROUP BY o.id, o.created_at, o.status;

-- 10. Доставки (для заказов в статусах paid, in_delivery, delivered)
INSERT INTO delivery (truck_id, order_id, order_created_at, status)
SELECT
    (SELECT id FROM truck ORDER BY random() + (o.id * 0) LIMIT 1),
    o.id,
    o.created_at,
    CASE o.status
        WHEN 'paid' THEN 'gathering'::delivery_status
        WHEN 'in_delivery' THEN 'in_transit'::delivery_status
        ELSE 'received'::delivery_status
        END
FROM orders o
WHERE o.status IN ('paid', 'in_delivery', 'delivered');

-- 11. Отзывы на товары (1500 отзывов строго на активные товары)
INSERT INTO product_review (product_id, user_id, description, rating, status, created_at)
SELECT
    (SELECT id FROM products WHERE is_active = TRUE ORDER BY random() + (g * 0) LIMIT 1),
    (SELECT id FROM users WHERE role = 'buyer' ORDER BY random() + (g * 0) LIMIT 1),
    'Синтетический отзыв #' || g || ': отличное качество и быстрая доставка.',
    1 + floor(random() * 5)::int,
    CASE WHEN g % 15 = 0 THEN 'hidden' ELSE 'published' END,
    now() - (random() * INTERVAL '300 days')
FROM generate_series(1, 1500) AS g;

-- 12. Отзывы на продавцов (400 отзывов)
INSERT INTO seller_review (seller_id, user_id, description, rating, status, created_at)
SELECT
    (SELECT id FROM sellers ORDER BY random() + (g * 0) LIMIT 1),
    (SELECT id FROM users WHERE role = 'buyer' ORDER BY random() + (g * 0) LIMIT 1),
    'Отзыв о работе магазина #' || g,
    2 + floor(random() * 4)::int,
    CASE WHEN g % 20 = 0 THEN 'hidden' ELSE 'published' END,
    now() - (random() * INTERVAL '300 days')
FROM generate_series(1, 400) AS g;

-- Обновление статистики планировщика после массовой загрузки данных
ANALYZE;
