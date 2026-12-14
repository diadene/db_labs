-- Продемонстрируйте обратную сторону индексов: сравните время
-- массовой вставки данных в таблицу с индексами и без них.

-- ============================================================
-- Демонстрация накладных расходов при использовании индексов
-- 10 000 искусственных товаров
-- ============================================================

DROP TABLE IF EXISTS products_with_idx;
DROP TABLE IF EXISTS products_no_idx;
-- Таблица без индексов
CREATE TEMP TABLE products_no_idx (
                                      LIKE products INCLUDING DEFAULTS INCLUDING IDENTITY
);

-- Таблица со всеми индексами исходной таблицы
CREATE TEMP TABLE products_with_idx (
                                        LIKE products INCLUDING ALL
);
-- Вставка без индексов
EXPLAIN (ANALYZE, BUFFERS, WAL)
INSERT INTO products_no_idx (
    seller_id,
    category_id,
    name,
    price,
    quantity,
    is_active
)
SELECT
    s.id,
    c.id,
    'IDXDEMO-' || LPAD(gs::text, 6, '0') || ' Тестовый товар',
    100.00 + (gs % 10000) * 10,
    100 + (gs % 5000),
    (gs % 2 = 0)
FROM generate_series(1, 10000) AS gs
         CROSS JOIN (
    SELECT id FROM sellers
    WHERE store_name = 'Coghill Electronics'
) AS s
         CROSS JOIN (
    SELECT id FROM categories
    WHERE name = 'Смартфоны'
) AS c;

-- Вставка с индексами
EXPLAIN (ANALYZE, BUFFERS, WAL)
INSERT INTO products_with_idx (
    seller_id,
    category_id,
    name,
    price,
    quantity,
    is_active
)
SELECT
    s.id,
    c.id,
    'IDXDEMO-' || LPAD(gs::text, 6, '0') || ' Тестовый товар',
    100.00 + (gs % 10000) * 10,
    100 + (gs % 5000),
    (gs % 2 = 0)
FROM generate_series(1, 10000) AS gs
         CROSS JOIN (
    SELECT id FROM sellers
    WHERE store_name = 'Coghill Electronics'
) AS s
         CROSS JOIN (
    SELECT id FROM categories
    WHERE name = 'Смартфоны'
) AS c;