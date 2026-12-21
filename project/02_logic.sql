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
        delta int;
    BEGIN

--         TODO: переделать логику
        IF tg_op = 'INSERT' THEN
            SELECT * INTO products_info FROM products WHERE id = NEW.product_id FOR UPDATE;
            IF NOT FOUND
                THEN RAISE EXCEPTION 'Продукт c id % не существует', NEW.product_id;
            ELSEIF NOT products_info.is_active
                THEN RAISE EXCEPTION 'Продукт % не активен', products_info.name;
            ELSEIF products_info.quantity < NEW.quantity
                THEN RAISE EXCEPTION 'Продукта % не хватает на складе', products_info.name;
            END IF;
            UPDATE products
            SET quantity =  quantity - NEW.quantity
            WHERE id = NEW.product_id;
            RETURN NEW;

        ELSEIF tg_op = 'UPDATE' THEN
            IF OLD.product_id = NEW.product_id THEN
                IF NEW.quantity - OLD.quantity > 0 THEN
                    delta = NEW.quantity - OLD.quantity;
                    SELECT * INTO products_info FROM products WHERE id = NEW.product_id FOR UPDATE;
                    IF products_info.quantity < delta THEN
                        RAISE EXCEPTION 'Несовпадение количества у товара %', products_info.name;
                    END IF;
                    UPDATE products SET quantity = quantity - delta WHERE id = NEW.product_id;
                ELSEIF NEW.quantity - OLD.quantity < 0 THEN
                    delta = NEW.quantity - OLD.quantity;
                    UPDATE products
                    SET quantity = quantity - delta WHERE id = NEW.product_id;
                END IF;
            ELSEIF OLD.product_id <> NEW.product_id THEN
                UPDATE products
                SET quantity = quantity + OLD.quantity WHERE id = OLD.product_id;
                SELECT * INTO products_info FROM products WHERE id = NEW.product_id FOR UPDATE;
                IF NOT FOUND
                THEN RAISE EXCEPTION 'Продукт c id % не существует', NEW.product_id;
                ELSEIF NOT products_info.is_active
                THEN RAISE EXCEPTION 'Продукт % не активен', products_info.name;
                ELSEIF products_info.quantity < NEW.quantity
                THEN RAISE EXCEPTION 'Продукта % не хватает на складе', products_info.name;
                END IF;
                UPDATE products
                SET quantity = quantity - NEW.quantity WHERE id = NEW.product_id;
            END IF;
            RETURN NEW;

        ELSEIF tg_op = 'DELETE' THEN
            UPDATE products
            SET quantity = quantity + OLD.quantity
            WHERE id = OLD.product_id;
            RETURN OLD;
        END IF;

    END;
    $$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER trg_update_products_quantity
    BEFORE INSERT OR UPDATE OF product_id, quantity OR DELETE ON order_items
    FOR EACH ROW
    EXECUTE FUNCTION update_products_quantity();

