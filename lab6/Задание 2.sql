-- Напишите запросы, извлекающие отдельные поля из JSONB (операторы
-- -> и ->>) и фильтрующие товары по вхождению фрагмента (оператор
-- @>).

SELECT products.attributes -> 'name' AS name_json,
       products.attributes ->> 'name' name_text
FROM products;

SELECT * FROM products WHERE attributes @> '{"is_active": false}';