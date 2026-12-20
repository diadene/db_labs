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
    BEGIN

--         TODO: переделать логику
        IF tg_op = 'INSERT' THEN
            BEGIN
                SELECT id FROM products WHERE id = NEW.product_id FOR UPDATE;
                IF NOT EXISTS(SELECT * FROM products WHERE id = NEW.product_id)
                    THEN RAISE EXCEPTION 'Продукт % не существует', NEW.product_id;
                ELSEIF EXISTS(SELECT is_active FROM products WHERE id = NEW.product_id)
                    THEN RAISE EXCEPTION 'Продукт % не активен', (SELECT name from products WHERE id = NEW.product_id);
                ELSEIF EXISTS(SELECT quantity from products WHERE quantity >= NEW.quantity)
                    THEN RAISE EXCEPTION 'Продукта % не хватает на складе', (SELECT name from products WHERE id = NEW.product_id);
                END IF;
            END;

        ELSEIF tg_op = 'UPDATE' THEN


        ELSEIF tg_op = 'DELETE' THEN


        END IF;

    END;
    $$ LANGUAGE plpgsql;