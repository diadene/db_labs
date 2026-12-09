-- Выберите два-три «тяжёлых» запроса из предыдущих работ и снимите
-- их планы командой EXPLAIN ANALYZE; зафиксируйте тип
-- сканирования и время.

EXPLAIN ANALYZE
SELECT p.id, product_review.id
FROM products AS p
         JOIN product_review ON p.id = product_review.product_id
WHERE rating <= 4;