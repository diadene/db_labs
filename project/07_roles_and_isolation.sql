-- Задание 7. Ролевая модель доступа (п. 2.9 ТЗ) и уровни изоляции транзакций (п. 2.10 ТЗ)

-- ============================================================================
-- ЧАСТЬ 1. РОЛЕВАЯ МОДЕЛЬ И РАЗГРАНИЧЕНИЕ ДОСТУПА (п. 2.9 ТЗ)
-- ============================================================================

-- 0. Безопасная предварительная очистка ролей при повторном запуске
DO $$
    BEGIN
        IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'marketplace_analyst') THEN
            ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE SELECT ON TABLES FROM marketplace_analyst;
            REVOKE ALL PRIVILEGES ON ALL TABLES IN SCHEMA public FROM marketplace_analyst;
            REVOKE USAGE ON SCHEMA public FROM marketplace_analyst;
        END IF;
        IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'marketplace_admin') THEN
            ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL PRIVILEGES ON TABLES FROM marketplace_admin;
            ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL PRIVILEGES ON SEQUENCES FROM marketplace_admin;
            ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE EXECUTE ON FUNCTIONS FROM marketplace_admin;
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

-- 1. Создание групповых ролей (NOLOGIN)
CREATE ROLE marketplace_analyst NOLOGIN;
CREATE ROLE marketplace_admin NOLOGIN;

-- 2. Настройка прав для роли аналитика (строго READ-ONLY)
GRANT USAGE ON SCHEMA public TO marketplace_analyst;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO marketplace_analyst;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT ON TABLES TO marketplace_analyst;

-- Явный запрет на изменение данных
REVOKE INSERT, UPDATE, DELETE, TRUNCATE ON ALL TABLES IN SCHEMA public FROM marketplace_analyst;

-- 3. Настройка прав для роли администратора БД (полные права на схему, таблицы, последовательности и функции)
GRANT USAGE, CREATE ON SCHEMA public TO marketplace_admin;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO marketplace_admin;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public TO marketplace_admin;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA public TO marketplace_admin;

ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL PRIVILEGES ON TABLES TO marketplace_admin;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL PRIVILEGES ON SEQUENCES TO marketplace_admin;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT EXECUTE ON FUNCTIONS TO marketplace_admin;

-- 4. Создание конкретных учётных записей (LOGIN) и назначение им ролей
CREATE ROLE user_analyst_demo LOGIN PASSWORD 'analyst_pass_2026';
CREATE ROLE user_admin_demo LOGIN PASSWORD 'admin_pass_2026';

ALTER ROLE user_analyst_demo SET search_path TO public;
ALTER ROLE user_admin_demo SET search_path TO public;

GRANT marketplace_analyst TO user_analyst_demo;
GRANT marketplace_admin TO user_admin_demo;

-- 5. Проверка разграничения прав в текущей сессии через переключение контекста (SET ROLE)

-- 5.1. Переключаемся в роль аналитика: чтение разрешено
SET ROLE user_analyst_demo;
SELECT count(*) AS total_products_visible_to_analyst FROM products;
SELECT * FROM v_seller_sales_summary LIMIT 5;

-- 5.2. Попытка аналитика изменить или удалить данные (ОЖИДАЕТСЯ ОШИБКА: permission denied for table products)
-- Выполни эту строку отдельно после выполнения блока выше, чтобы зафиксировать лог отказа доступа:
-- DELETE FROM products WHERE id = 1;

-- Возвращаем исходную роль владельца БД
RESET ROLE;

-- 5.3. Переключаемся в роль администратора: полный доступ и работа с последовательностями разрешены
SET ROLE user_admin_demo;
INSERT INTO truck (truck_number, model) VALUES ('X999XX77', 'Test Admin Truck');
DELETE FROM truck WHERE truck_number = 'X999XX77';
RESET ROLE;


-- ============================================================================
-- ЧАСТЬ 2. МОДЕЛИРОВАНИЕ И УСТРАНЕНИЕ АНОМАЛИИ НЕПОВТОРЯЕМОГО ЧТЕНИЯ (п. 2.10 ТЗ)
-- ============================================================================
-- Инструкция: открой ДВЕ параллельные вкладки SQL-консоли (Сессия А и Сессия Б)
-- и выполняй команды строго по шагам 1 -> 2 -> 3 -> 4.

-- ----------------------------------------------------------------------------
-- СЦЕНАРИЙ 2.1. Воспроизведение аномалии Non-Repeatable Read на уровне READ COMMITTED
-- ----------------------------------------------------------------------------

-- [ШАГ 1 — Сессия А]: Начинаем транзакцию READ COMMITTED и читаем цену товара id = 1
/*
BEGIN TRANSACTION ISOLATION LEVEL READ COMMITTED;
SELECT id, name, price FROM products WHERE id = 1;
-- Вернётся текущая цена (например, 15000.00). Транзакцию НЕ закрываем!
*/

-- [ШАГ 2 — Сессия Б]: В параллельной вкладке меняем цену этого же товара и фиксируем (COMMIT)
/*
BEGIN;
UPDATE products SET price = price + 1000.00 WHERE id = 1;
COMMIT;
*/

-- [ШАГ 3 — Сессия А]: Повторно читаем ту же самую строку внутри всё ещё открытой транзакции
/*
SELECT id, name, price FROM products WHERE id = 1;
-- РЕЗУЛЬТАТ: цена изменилась (+1000.00) внутри одной транзакции! Аномалия неповторяемого чтения воспроизведена.
COMMIT;
*/

-- ----------------------------------------------------------------------------
-- СЦЕНАРИЙ 2.2. Устранение аномалии на уровне REPEATABLE READ
-- ----------------------------------------------------------------------------

-- [ШАГ 1 — Сессия А]: Начинаем транзакцию REPEATABLE READ и читаем текущую цену товара id = 1
/*
BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;
SELECT id, name, price FROM products WHERE id = 1;
-- Снимок данных (Snapshot) зафиксирован на момент первого SELECT. Транзакцию НЕ закрываем!
*/

-- [ШАГ 2 — Сессия Б]: В параллельной вкладке снова обновляем цену товара id = 1 и делаем COMMIT
/*
BEGIN;
UPDATE products SET price = price + 1000.00 WHERE id = 1;
COMMIT;
*/

-- [ШАГ 3 — Сессия А]: Повторно выполняем тот же SELECT внутри открытой транзакции REPEATABLE READ
/*
SELECT id, name, price FROM products WHERE id = 1;
-- РЕЗУЛЬТАТ: вернулась прежняя цена из снимка транзакции Сессии А! Аномалия неповторяемого чтения устранена.
COMMIT;
*/

-- [ШАГ 4 — Сессия А]: После завершения транзакции (COMMIT) новый запрос увидит уже обновлённую цену
/*
SELECT id, name, price FROM products WHERE id = 1;
*/
