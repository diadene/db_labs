DROP TABLE IF EXISTS users,
    sellers,
    categories,
    products,
    seller_review,
    basket,
    basket_items,
    orders,
    order_items,
    payment,
    truck,
    delivery,
    product_review;

DROP TYPE IF EXISTS user_role, paid_method, order_status, delivery_status;
DROP FUNCTION IF EXISTS check_seller_role();
DROP FUNCTION IF EXISTS check_user_replace_role();

