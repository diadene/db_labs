-- //// Проверка триггеров ////

-- NOTE: Сценарий 1. Проверка trg_check_seller_role
-- Вставка пользователя с ролью 'buyer' в таблицу sellers
INSERT INTO users (name, email, phone, role)
VALUES (
        'test_name', 'test_email@mail.com', '6767676767', 'buyer'
       );

INSERT INTO sellers (user_id, store_name, description)
VALUES ((SELECT id FROM users WHERE email = 'test_email@mail.com'), 'TEST STORE', 'Testing Store');

DELETE FROM users
    WHERE name = 'test_name';

-- NOTE: Сценарий 2. Проверка trg_check_user_replace_role
-- Вставка пользователя с ролью 'seller' в таблицу sellers, изменение роли на administrator

INSERT INTO users (name, email, phone, role)
VALUES (
           'test_name', 'test_email@mail.com', '6767676767', 'seller'
       );

INSERT INTO sellers (user_id, store_name, description)
VALUES ((SELECT id FROM users WHERE email = 'test_email@mail.com'), 'TEST STORE', 'Testing Store');

UPDATE users
SET role = 'administrator'
WHERE name = 'test_name';

DELETE FROM sellers
WHERE store_name = 'TEST STORE';

DELETE FROM users
WHERE name = 'test_name';


-- NOTE: Сценарий 3. Проверка trg_check_existing_product_to_product_review
-- 3.1. Создание отзыва на несуществующий продукт

-- Набор 1: базовые записи (продавец, покупатель, категория) для случая с несуществующим product_id
INSERT INTO users (name, email, phone, role)
VALUES
    ('Seller One', 'seller_rev@mail.com', '+79001112233', 'seller'),
    ('Buyer One', 'buyer_rev@mail.com', '+79004445566', 'buyer');

INSERT INTO sellers (user_id, store_name, description)
VALUES (
           (SELECT id FROM users WHERE email = 'seller_rev@mail.com'),
           'Review Test Store',
           'Магазин для проверки отзывов'
       );

INSERT INTO categories (parent_id, name)
VALUES (NULL, 'Тестовая категория');

INSERT INTO product_review (product_id, user_id, description, rating)
VALUES ( 999999, (SELECT id FROM users WHERE email = 'buyer_rev@mail.com'), 'test',  4);

-- 3.2. Создание отзыва на неактивный продукт

-- Набор 2: неактивный товар (is_active = FALSE) для второго случая
INSERT INTO products (seller_id, category_id, name, price, quantity, attributes, is_active)
VALUES (
           (SELECT id FROM sellers WHERE store_name = 'Review Test Store'),
           (SELECT id FROM categories WHERE name = 'Тестовая категория'),
           'Неактивный тестовый товар',
           1500.00,
           5,
           '{"color": "black"}'::jsonb,
           FALSE
       );

INSERT INTO product_review (product_id, user_id, description, rating)
VALUES ( (SELECT id from products WHERE name = 'Неактивный тестовый товар'),
         (SELECT id FROM users WHERE email = 'buyer_rev@mail.com'),
        'test',
        4);

-- NOTE: Сценарий 4. Проверка trg_update_products_quantity (списание, возврат и контроль остатка товара при изменении order_items)

INSERT INTO products (seller_id, category_id, name, price, quantity, attributes, is_active)
VALUES
    (
        (SELECT id FROM sellers WHERE store_name = 'Review Test Store'),
        (SELECT id FROM categories WHERE name = 'Тестовая категория'),
        'Активный тестовый товар А',
        2500.00,
        10,
        '{"color": "white", "weight_g": 320}'::jsonb,
        TRUE
    ),
    (
        (SELECT id FROM sellers WHERE store_name = 'Review Test Store'),
        (SELECT id FROM categories WHERE name = 'Тестовая категория'),
        'Активный тестовый товар Б',
        4990.00,
        5,
        '{"color": "blue", "warranty_months": 12}'::jsonb,
        TRUE
    ),
    (
        (SELECT id FROM sellers WHERE store_name = 'Review Test Store'),
        (SELECT id FROM categories WHERE name = 'Тестовая категория'),
        'Неактивный тестовый товар В',
        1200.00,
        8,
        '{"color": "gray"}'::jsonb,
        FALSE
    );

INSERT INTO orders (user_id, address)
VALUES ((SELECT id FROM users WHERE email = 'buyer_rev@mail.com' LIMIT 1), 'test_address');

-- 4.1 Попытка добавить в заказ товар с количеством больше остатка на складе

INSERT INTO order_items (order_id, product_id, quantity, unit_price)
VALUES ((SELECT id FROM orders WHERE address = 'test_address'),
        (SELECT id from products WHERE name = 'Активный тестовый товар А'),
        15,
        (SELECT price FROM products WHERE name = 'Активный тестовый товар А'));


-- 4.2 Добавление позиции и изменение количества (учеличение / уменьшение)

INSERT INTO order_items (order_id, product_id, quantity, unit_price)
VALUES ((SELECT id FROM orders WHERE address = 'test_address'),
        (SELECT id from products WHERE name = 'Активный тестовый товар А'),
        4,
        (SELECT price FROM products WHERE name = 'Активный тестовый товар А'));

UPDATE order_items
SET quantity = quantity + 3
WHERE order_id = (SELECT id FROM orders WHERE address = 'test_address');

UPDATE order_items
SET quantity = quantity + 5
WHERE order_id = (SELECT id FROM orders WHERE address = 'test_address');

UPDATE order_items
SET quantity = quantity - 5
WHERE order_id = (SELECT id FROM orders WHERE address = 'test_address');

-- 4.3 Замена товара в позиции и удаление позиции из заказа

UPDATE order_items
SET product_id = (SELECT id FROM products WHERE name = 'Активный тестовый товар Б')
WHERE order_id = (SELECT id FROM orders WHERE address = 'test_address');

DELETE FROM order_items WHERE order_id = (SELECT id FROM orders WHERE address = 'test_address');

SELECT * FROM products WHERE quantity = 10 OR quantity = 5;















-- NOTE: Удаление всех данных из таблиц и сброс счетчика ID
TRUNCATE TABLE users, sellers, products, product_review, seller_review, categories, orders, order_items  RESTART IDENTITY CASCADE;
