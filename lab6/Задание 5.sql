-- Создайте GIN-индекс по столбцу JSONB и покажите на плане, что
-- запрос с оператором @> стал использовать индекс.

DROP INDEX IF EXISTS idx_attr_gin;
CREATE INDEX idx_attr_gin ON products USING GIN (attributes);
EXPLAIN ANALYSE
SELECT attributes FROM products
WHERE attributes @> '{"seller_id" : 21}';