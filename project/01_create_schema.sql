-- Задание 1. Создание завершенной схемы БД 3НФ

CREATE TYPE user_role AS ENUM ('buyer', 'seller', 'administrator');
CREATE TYPE paid_method AS ENUM ('card', 'cash');
CREATE TYPE order_status AS ENUM ('created', 'paid', 'in_delivery', 'delivered', 'cancelled');
CREATE TYPE delivery_status AS ENUM ('gathering', 'handed_to_courier', 'in_transit', 'received');

CREATE TABLE users (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name VARCHAR(30) NOT NULL,
    email VARCHAR NOT NULL UNIQUE,     -- можно использовать как естественный ключ
    phone VARCHAR(19) NOT NULL,    -- максимальное количество символов в номере телефона - 19
    role user_role NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE sellers (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id BIGINT NOT NULL UNIQUE REFERENCES users(id) ON DELETE RESTRICT ON UPDATE CASCADE,
    store_name VARCHAR(80) NOT NULL UNIQUE,    -- один пользователь не может иметь 2 магазина с одинаковым названием
    description TEXT NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE categories (
     id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
     parent_id BIGINT REFERENCES categories(id) ON DELETE RESTRICT ON UPDATE CASCADE,
     name TEXT NOT NULL UNIQUE,
     created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE products (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    seller_id BIGINT NOT NULL REFERENCES sellers(id) ON DELETE RESTRICT ON UPDATE CASCADE,
    category_id BIGINT NOT NULL REFERENCES  categories(id) ON DELETE RESTRICT ON UPDATE CASCADE,
    name VARCHAR(80) NOT NULL,
    price numeric(12, 2) NOT NULL CHECK ( price > 0.00 ),
    quantity INT NOT NULL CHECK ( quantity >= 0 ),
    attributes jsonb,
    is_active BOOLEAN NOT NULL DEFAULT FALSE,
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE seller_review (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    seller_id BIGINT NOT NULL REFERENCES sellers(id) ON DELETE CASCADE  ON UPDATE CASCADE,
    user_id BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE ON UPDATE CASCADE,
    description TEXT,
    rating INT CHECK (rating BETWEEN 1 AND 5),
    status VARCHAR(20) NOT NULL DEFAULT 'published' CHECK ( status IN ('published', 'hidden')),
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE basket (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id BIGINT NOT NULL UNIQUE REFERENCES users(id) ON DELETE CASCADE ON UPDATE CASCADE,
    created_at timestamptz NOT NULL DEFAULT now()
);

-- Ассоциативная таблица

CREATE TABLE basket_items (
    basket_id BIGINT NOT NULL REFERENCES basket(id) ON DELETE CASCADE ON UPDATE CASCADE,
    product_id BIGINT NOT NULL REFERENCES products(id) ON DELETE CASCADE ON UPDATE CASCADE,
    PRIMARY KEY (basket_id, product_id),
    quantity INT NOT NULL CHECK ( quantity > 0 )
);

-- Партиционированная таблица заказов (RANGE по дате создания)
CREATE TABLE orders (
    id BIGINT GENERATED ALWAYS AS IDENTITY,
    user_id BIGINT NOT NULL REFERENCES users(id) ON DELETE RESTRICT ON UPDATE CASCADE,
    status order_status NOT NULL DEFAULT 'created',
    address VARCHAR(255) NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (id, created_at)
) PARTITION BY RANGE (created_at);

-- Секции (партиции) таблицы orders
CREATE TABLE orders_2025 PARTITION OF orders
    FOR VALUES FROM ('2025-01-01 00:00:00+00') TO ('2026-01-01 00:00:00+00');

CREATE TABLE orders_2026 PARTITION OF orders
    FOR VALUES FROM ('2026-01-01 00:00:00+00') TO ('2027-01-01 00:00:00+00');

CREATE TABLE orders_default PARTITION OF orders DEFAULT;

-- Дочерние таблицы с составными внешними ключами (order_id, order_created_at)
CREATE TABLE order_items (
    order_id BIGINT NOT NULL,
    order_created_at timestamptz NOT NULL,
    product_id BIGINT NOT NULL REFERENCES products(id) ON DELETE RESTRICT ON UPDATE CASCADE,
    PRIMARY KEY (order_id, order_created_at, product_id),
    FOREIGN KEY (order_id, order_created_at) REFERENCES orders(id, created_at) ON DELETE CASCADE ON UPDATE CASCADE,
    quantity INT NOT NULL CHECK ( quantity > 0 ),
    unit_price numeric(12, 2) NOT NULL CHECK ( unit_price > 0 )
);


CREATE TABLE payment (
     id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
     order_id BIGINT NOT NULL,
     order_created_at timestamptz NOT NULL,
     UNIQUE (order_id, order_created_at),
     FOREIGN KEY (order_id, order_created_at) REFERENCES orders(id, created_at) ON DELETE CASCADE ON UPDATE CASCADE,
     amount numeric(12, 2) NOT NULL CHECK ( amount > 0 ),
     method paid_method NOT NULL DEFAULT 'cash',
     paid BOOLEAN NOT NULL DEFAULT FALSE,
     created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE truck (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    truck_number VARCHAR(20) NOT NULL UNIQUE,
    model TEXT NOT NULL
);


CREATE TABLE delivery (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    truck_id BIGINT NOT NULL REFERENCES truck(id) ON DELETE RESTRICT ON UPDATE CASCADE,
    order_id BIGINT NOT NULL,
    order_created_at timestamptz NOT NULL,
    UNIQUE (order_id, order_created_at),
    FOREIGN KEY (order_id, order_created_at) REFERENCES orders(id, created_at) ON DELETE CASCADE ON UPDATE CASCADE,
    status delivery_status NOT NULL DEFAULT 'gathering'
);

CREATE TABLE product_review (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    product_id BIGINT NOT NULL REFERENCES products(id) ON DELETE CASCADE ON UPDATE CASCADE,
    user_id BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE ON UPDATE CASCADE,
    description TEXT,
    rating INT CHECK ( rating BETWEEN 1 AND 5),
    status VARCHAR(20) NOT NULL DEFAULT 'published' CHECK ( status IN ('published', 'hidden')),
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE order_status_history (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    order_id BIGINT NOT NULL,
    order_created_at timestamptz NOT NULL,
    FOREIGN KEY (order_id, order_created_at) REFERENCES orders(id, created_at) ON DELETE CASCADE ON UPDATE CASCADE,
    old_status order_status NOT NULL,
    new_status order_status NOT NULL,
    changed_at timestamptz NOT NULL DEFAULT now()
);

