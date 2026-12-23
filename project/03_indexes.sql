-- Задание 3. Индексация и оптимизация запросов

-- 1. Индексы на внешние ключи (ускорение JOIN и каскадных операций)
CREATE INDEX IF NOT EXISTS idx_categories_parent_id ON categories (parent_id);
CREATE INDEX IF NOT EXISTS idx_products_seller_id ON products (seller_id);
CREATE INDEX IF NOT EXISTS idx_products_category_id ON products (category_id);

CREATE INDEX IF NOT EXISTS idx_basket_items_product_id ON basket_items (product_id);
CREATE INDEX IF NOT EXISTS idx_order_items_product_id ON order_items (product_id);

CREATE INDEX IF NOT EXISTS idx_orders_user_id ON orders (user_id);
CREATE INDEX IF NOT EXISTS idx_delivery_truck_id ON delivery (truck_id);

CREATE INDEX IF NOT EXISTS idx_product_review_product_id ON product_review (product_id);
CREATE INDEX IF NOT EXISTS idx_product_review_user_id ON product_review (user_id);
CREATE INDEX IF NOT EXISTS idx_seller_review_seller_id ON seller_review (seller_id);
CREATE INDEX IF NOT EXISTS idx_seller_review_user_id ON seller_review (user_id);

CREATE INDEX IF NOT EXISTS idx_order_status_history_order ON order_status_history (order_id, order_created_at);

-- 2. Составные и частичные индексы под частые бизнес-фильтры
-- Витрина каталога: выборка активных товаров в категории с сортировкой по цене
CREATE INDEX IF NOT EXISTS idx_products_active_cat_price
    ON products (category_id, price)
    WHERE is_active = TRUE;

-- Операционный поиск заказов по статусу и дате создания
CREATE INDEX IF NOT EXISTS idx_orders_status_created_at
    ON orders (status, created_at DESC);

-- Выборка только опубликованных отзывов на товар (частичный индекс)
CREATE INDEX IF NOT EXISTS idx_product_review_published
    ON product_review (product_id, created_at DESC)
    WHERE status = 'published';

-- 3. GIN-индекс для поиска по характеристикам товаров в формате JSONB (оператор @>)
CREATE INDEX IF NOT EXISTS idx_products_attributes_gin
    ON products USING GIN (attributes jsonb_path_ops);
