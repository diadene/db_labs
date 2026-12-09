-- Добавьте к товарам столбец типа JSONB для хранения характеристик и
-- заполните его для разных категорий товаров.

ALTER TABLE products
ADD COLUMN IF NOT EXISTS attributes JSONB;

UPDATE products
SET attributes = to_jsonb(products) - 'attributes';
-- Минус это тот столбец, который не будет добавлен

