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
    product_review,
    order_status_history;

DROP TYPE IF EXISTS user_role, paid_method, order_status, delivery_status;
DROP FUNCTION IF EXISTS check_seller_role();
DROP FUNCTION IF EXISTS check_user_replace_role();
DROP FUNCTION IF EXISTS check_existing_product_to_product_review();
DROP FUNCTION IF EXISTS update_products_quantity();
DROP FUNCTION IF EXISTS log_order_status_change();
DROP FUNCTION IF EXISTS create_order_from_basket(BIGINT, VARCHAR, paid_method);
DROP FUNCTION IF EXISTS cancel_order(BIGINT);
DROP FUNCTION IF EXISTS update_delivery_status(BIGINT, delivery_status);