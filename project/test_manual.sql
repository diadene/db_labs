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
VALUES ( 999999, 1, 'test',  4);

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






-- NOTE: Удаление всех данных из таблиц и сброс счетчика ID
TRUNCATE TABLE users, sellers, products, product_review, seller_review, categories  RESTART IDENTITY CASCADE;