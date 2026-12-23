-- Скрипт очистки всех объектов базы данных (порядок: представления -> таблицы -> функции -> типы)

DROP MATERIALIZED VIEW IF EXISTS mv_weekly_top_products;
DROP VIEW IF EXISTS v_active_products_catalog, v_seller_sales_summary;

DROP TABLE IF EXISTS
    order_status_history,
    product_review,
    delivery,
    truck,
    payment,
    order_items,
    orders,
    basket_items,
    basket,
    seller_review,
    products,
    categories,
    sellers,
    users;

DROP FUNCTION IF EXISTS refresh_mv_weekly_top_products();
DROP FUNCTION IF EXISTS check_seller_role();
DROP FUNCTION IF EXISTS check_user_replace_role();
DROP FUNCTION IF EXISTS check_existing_product_to_product_review();
DROP FUNCTION IF EXISTS update_products_quantity();
DROP FUNCTION IF EXISTS log_order_status_change();
DROP FUNCTION IF EXISTS create_order_from_basket(BIGINT, VARCHAR, paid_method);
DROP FUNCTION IF EXISTS cancel_order(BIGINT);
DROP FUNCTION IF EXISTS update_delivery_status(BIGINT, delivery_status);

DROP TYPE IF EXISTS user_role, paid_method, order_status, delivery_status;

-- Очистка ролей и прав доступа (из 07_roles_and_isolation.sql)
DO $$
    BEGIN
        IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'marketplace_analyst') THEN
            REVOKE ALL PRIVILEGES ON ALL TABLES IN SCHEMA public FROM marketplace_analyst;
            REVOKE USAGE ON SCHEMA public FROM marketplace_analyst;
        END IF;
        IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'marketplace_admin') THEN
            REVOKE ALL PRIVILEGES ON ALL TABLES IN SCHEMA public FROM marketplace_admin;
            REVOKE ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public FROM marketplace_admin;
            REVOKE ALL PRIVILEGES ON ALL FUNCTIONS IN SCHEMA public FROM marketplace_admin;
            REVOKE USAGE, CREATE ON SCHEMA public FROM marketplace_admin;
        END IF;
    END
$$;

DROP ROLE IF EXISTS user_analyst_demo;
DROP ROLE IF EXISTS user_admin_demo;
DROP ROLE IF EXISTS marketplace_analyst;
DROP ROLE IF EXISTS marketplace_admin;
