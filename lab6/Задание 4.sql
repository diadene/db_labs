-- Добавьте подходящие B-tree-индексы и повторно снимите планы;
-- сравните время и тип сканирования до и после, объясните изменение
-- плана.

DROP INDEX IF EXISTS idx_product_review_product_id;
DROP INDEX IF EXISTS idx_product_review_rating_prod_id;

CREATE INDEX idx_product_review_product_id ON product_review (product_id);
CREATE INDEX idx_product_review_rating_prod_id ON product_review (rating, product_id) INCLUDE (id);

EXPLAIN ANALYZE
SELECT p.id, product_review.id
FROM products AS p
JOIN product_review ON p.id = product_review.product_id
WHERE rating <= 4;
