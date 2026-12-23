-- Задание 2. Серверная логика PL/pgSQL

-- Функция и триггер для проверки правильной роли для добавления пользователя в таблицу sellers
CREATE OR REPLACE FUNCTION check_seller_role()
    RETURNS TRIGGER AS $$
BEGIN
    IF NOT EXISTS (SELECT * FROM users WHERE id = NEW.user_id AND role = 'seller')
    THEN RAISE EXCEPTION 'Пользователь % не имеет роли seller', NEW.user_id;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER trg_check_seller_role
    BEFORE INSERT OR UPDATE ON sellers
    FOR EACH ROW
EXECUTE FUNCTION check_seller_role();

-- Функция и триггер для отката изменения роли пользователя при записи в таблице sellers
CREATE OR REPLACE FUNCTION check_user_replace_role()
    RETURNS TRIGGER AS $$
BEGIN
    IF OLD.role = 'seller'
        AND EXISTS (SELECT 1 FROM sellers WHERE user_id = OLD.id)
        AND OLD.role <> NEW.role
    THEN RAISE EXCEPTION 'Пользователь % все еще присутствует в таблице sellers', OLD.id;
    END IF;
    RETURN NEW;

END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER trg_check_user_replace_role
    BEFORE UPDATE OF role ON users
    FOR EACH ROW
EXECUTE FUNCTION check_user_replace_role();

-- Функция и триггер запрета отзыва на несуществующий или неактивный товар
CREATE OR REPLACE FUNCTION check_existing_product_to_product_review()
    RETURNS TRIGGER AS $$
    BEGIN
        IF NOT EXISTS(SELECT id FROM products WHERE id = NEW.product_id AND is_active = TRUE)
    THEN RAISE EXCEPTION 'Продукт % не существует или не активен', NEW.product_id;
    END IF;
    RETURN NEW;
    END;

    $$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER trg_check_existing_product_to_product_review
    BEFORE INSERT OR UPDATE OF product_id ON product_review
    FOR EACH ROW
EXECUTE FUNCTION check_existing_product_to_product_review();

CREATE OR REPLACE FUNCTION update_products_quantity()
    RETURNS TRIGGER AS $$
DECLARE
    products_info products%ROWTYPE;
    delta INT;
    curr_status order_status;
BEGIN

    -- Добавление позиции в заказ
    IF TG_OP = 'INSERT' THEN

        SELECT status
        INTO curr_status
        FROM orders
        WHERE id = NEW.order_id
          AND created_at = NEW.order_created_at
            FOR UPDATE;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Заказ % не найден', NEW.order_id;
        END IF;

        IF curr_status = 'cancelled' THEN
            RAISE EXCEPTION 'Невозможно добавить товар в отменённый заказ %', NEW.order_id;
        END IF;

        SELECT *
        INTO products_info
        FROM products
        WHERE id = NEW.product_id
            FOR UPDATE;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Продукт с id % не существует', NEW.product_id;
        ELSIF NOT products_info.is_active THEN
            RAISE EXCEPTION 'Продукт % не активен', products_info.name;
        ELSIF products_info.quantity < NEW.quantity THEN
            RAISE EXCEPTION 'Продукта % не хватает на складе', products_info.name;
        END IF;

        UPDATE products
        SET quantity = quantity - NEW.quantity
        WHERE id = NEW.product_id;

        RETURN NEW;


        -- Изменение существующей позиции
    ELSIF TG_OP = 'UPDATE' THEN

        -- Запрещаем перенос позиции в другой заказ
        IF NEW.order_id IS DISTINCT FROM OLD.order_id
            OR NEW.order_created_at IS DISTINCT FROM OLD.order_created_at THEN
            RAISE EXCEPTION 'Нельзя переносить позицию между заказами';
        END IF;

        SELECT status
        INTO curr_status
        FROM orders
        WHERE id = OLD.order_id
          AND created_at = OLD.order_created_at
            FOR UPDATE;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Заказ % не найден', OLD.order_id;
        END IF;

        IF curr_status = 'cancelled' THEN
            RAISE EXCEPTION 'Невозможно изменить позиции отменённого заказа %', OLD.order_id;
        END IF;

        -- Если товар остался прежним
        IF OLD.product_id = NEW.product_id THEN

            delta := NEW.quantity - OLD.quantity;

            IF delta > 0 THEN

                SELECT *
                INTO products_info
                FROM products
                WHERE id = NEW.product_id
                    FOR UPDATE;

                IF NOT FOUND THEN
                    RAISE EXCEPTION 'Продукт с id % не существует', NEW.product_id;
                ELSIF NOT products_info.is_active THEN
                    RAISE EXCEPTION 'Продукт % не активен', products_info.name;
                ELSIF products_info.quantity < delta THEN
                    RAISE EXCEPTION 'Продукта % не хватает на складе', products_info.name;
                END IF;

                UPDATE products
                SET quantity = quantity - delta
                WHERE id = NEW.product_id;

            ELSIF delta < 0 THEN

                UPDATE products
                SET quantity = quantity - delta
                WHERE id = OLD.product_id;

            END IF;

            -- Если товар заменяется другим
        ELSE

            SELECT *
            INTO products_info
            FROM products
            WHERE id = NEW.product_id
                FOR UPDATE;

            IF NOT FOUND THEN
                RAISE EXCEPTION 'Продукт с id % не существует', NEW.product_id;
            ELSIF NOT products_info.is_active THEN
                RAISE EXCEPTION 'Продукт % не активен', products_info.name;
            ELSIF products_info.quantity < NEW.quantity THEN
                RAISE EXCEPTION 'Продукта % не хватает на складе', products_info.name;
            END IF;

            -- Возвращаем прежний товар
            UPDATE products
            SET quantity = quantity + OLD.quantity
            WHERE id = OLD.product_id;

            -- Списываем новый товар
            UPDATE products
            SET quantity = quantity - NEW.quantity
            WHERE id = NEW.product_id;

        END IF;

        RETURN NEW;


        -- Удаление позиции из заказа
    ELSIF TG_OP = 'DELETE' THEN

        SELECT status
        INTO curr_status
        FROM orders
        WHERE id = OLD.order_id
          AND created_at = OLD.order_created_at
            FOR UPDATE;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Заказ % не найден', OLD.order_id;
        END IF;

        IF curr_status = 'cancelled' THEN
            RAISE EXCEPTION 'Невозможно удалить позиции отменённого заказа %', OLD.order_id;
        END IF;

        UPDATE products
        SET quantity = quantity + OLD.quantity
        WHERE id = OLD.product_id;

        RETURN OLD;

    END IF;

    RETURN NULL;

END;
$$ LANGUAGE plpgsql;


CREATE OR REPLACE TRIGGER trg_update_products_quantity
    BEFORE INSERT OR UPDATE OF product_id, quantity OR DELETE
    ON order_items
    FOR EACH ROW
EXECUTE FUNCTION update_products_quantity();

-- Функция и триггер для аудита изменения статусов заказа
CREATE OR REPLACE FUNCTION log_order_status_change()
    RETURNS TRIGGER AS $$
BEGIN
    IF OLD.status IS DISTINCT FROM NEW.status THEN
        INSERT INTO order_status_history (order_id, order_created_at, old_status, new_status)
        VALUES (NEW.id, NEW.created_at, OLD.status, NEW.status);
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;


CREATE OR REPLACE TRIGGER trg_log_order_status_change
    AFTER UPDATE OF status ON orders
    FOR EACH ROW
EXECUTE FUNCTION log_order_status_change();


-- NOTE: Функции:


-- 1. Функция оформления заказа
CREATE OR REPLACE FUNCTION create_order_from_basket(p_user_id BIGINT, p_address VARCHAR, p_method paid_method)
    RETURNS BIGINT AS $$
DECLARE
    v_order_id BIGINT;
    v_order_created_at timestamptz;
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM basket
                          JOIN basket_items ON basket.id = basket_items.basket_id
        WHERE user_id = p_user_id
    ) THEN
        RAISE EXCEPTION 'Корзина пользователя с ID % не найдена либо пуста', p_user_id;
    END IF;

    INSERT INTO orders (user_id, address)
    VALUES (p_user_id, p_address)
    RETURNING id, created_at INTO v_order_id, v_order_created_at;

    INSERT INTO order_items (order_id, order_created_at, product_id, quantity, unit_price)
    SELECT v_order_id, v_order_created_at, basket_items.product_id, basket_items.quantity, products.price
    FROM basket_items
             JOIN products ON basket_items.product_id = products.id
             JOIN basket ON basket_items.basket_id = basket.id
    WHERE basket.user_id = p_user_id;

    INSERT INTO payment (order_id, order_created_at, amount, method)
    VALUES (
               v_order_id,
               v_order_created_at,
               (SELECT SUM(quantity * unit_price) FROM order_items WHERE order_id = v_order_id),
               p_method
           );

    DELETE FROM basket_items WHERE basket_id = (SELECT id FROM basket WHERE user_id = p_user_id);
    RETURN v_order_id;
END;
$$ LANGUAGE plpgsql;

-- 2. Функция отмены заказа
CREATE OR REPLACE FUNCTION cancel_order(p_order_id BIGINT)
    RETURNS VOID AS $$
DECLARE
    curr_status order_status;
BEGIN
    SELECT status
    INTO curr_status
    FROM orders
    WHERE id = p_order_id
        FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Заказ под номером % не найден', p_order_id;
    ELSEIF curr_status = 'cancelled' OR curr_status = 'delivered' THEN
        RAISE EXCEPTION 'Заказ % со статусом % не может быть отменен', p_order_id, curr_status;
    END IF;

    UPDATE orders
    SET status = 'cancelled'
    WHERE id = p_order_id;

END;
$$ LANGUAGE plpgsql;

-- 3. Функция смены статуса доставки
CREATE OR REPLACE FUNCTION update_delivery_status(
    p_delivery_id BIGINT,
    p_new_status delivery_status
)
    RETURNS VOID AS $$
DECLARE
    curr_status delivery_status;
    curr_order_id BIGINT;
    curr_order_status order_status;
BEGIN
    SELECT status, order_id
    INTO curr_status, curr_order_id
    FROM delivery
    WHERE id = p_delivery_id
        FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Запись доставки с ID % не найдена', p_delivery_id;
    END IF;

    IF curr_status = 'received' THEN
        RAISE EXCEPTION 'Доставка % уже завершена (статус: %), изменение невозможно', p_delivery_id, curr_status;
    END IF;

    IF curr_status = p_new_status THEN
        RAISE EXCEPTION 'Доставка % уже находится в статусе %', p_delivery_id, p_new_status;
    END IF;

    SELECT status
    INTO curr_order_status
    FROM orders
    WHERE id = curr_order_id
        FOR UPDATE;

    IF curr_order_status = 'cancelled' THEN
        RAISE EXCEPTION 'Невозможно изменить статус доставки %: связанный заказ % отменён', p_delivery_id, curr_order_id;
    END IF;

    UPDATE delivery
    SET status = p_new_status
    WHERE id = p_delivery_id;

    -- Синхронизация статуса заказа (при смене статуса автоматически сработает триггер аудита trg_log_order_status_change)
    IF p_new_status IN ('handed_to_courier', 'in_transit') AND curr_order_status <> 'in_delivery' THEN
        UPDATE orders
        SET status = 'in_delivery'
        WHERE id = curr_order_id;
    ELSIF p_new_status = 'received' AND curr_order_status <> 'delivered' THEN
        UPDATE orders
        SET status = 'delivered'
        WHERE id = curr_order_id;
    END IF;
END;
$$ LANGUAGE plpgsql;

-- Функция возврата товаров на склад при отмене заказа
CREATE OR REPLACE FUNCTION return_products_on_order_cancel()
    RETURNS TRIGGER AS $$
DECLARE
    item RECORD;
BEGIN
    IF OLD.status <> 'cancelled' AND NEW.status = 'cancelled' THEN

        FOR item IN
            SELECT product_id, quantity
            FROM order_items
            WHERE order_id = NEW.id
              AND order_created_at = NEW.created_at
            ORDER BY product_id
            LOOP
                UPDATE products
                SET quantity = quantity + item.quantity
                WHERE id = item.product_id;
            END LOOP;

    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER trg_return_products_on_order_cancel
    AFTER UPDATE OF status ON orders
    FOR EACH ROW
EXECUTE FUNCTION return_products_on_order_cancel();