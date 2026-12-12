-- Olist delivery-time project - database schema (SQLite).
--
-- The database is built from the raw Olist CSVs in data/ by data_cleaned.py:
--     python data_cleaned.py        -- writes output/data/olist.db
-- The column names below match that database exactly. Primary keys, foreign keys
-- and indexes are declared here so the tables can also be rebuilt by hand.
--
-- Order counts: 99,441 orders, 112,650 order items, 103,883 payment rows,
-- 98,673 reviews (one per order), 32,951 products, 3,095 sellers, 99,441 customers,
-- 19,015 zip-code centroids.

PRAGMA foreign_keys = ON;

-- ---------------------------------------------------------------------------
-- customers  <- data/olist_customers_dataset.csv
-- one row per order-customer; customer_unique_id is the real person
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS customers;
CREATE TABLE customers (
    customer_id              TEXT PRIMARY KEY,
    customer_unique_id       TEXT NOT NULL,
    customer_zip_code_prefix INTEGER,
    customer_city            TEXT,
    customer_state           TEXT            -- 2-letter Brazilian state code (UF)
);
CREATE INDEX idx_customers_state ON customers(customer_state);

-- ---------------------------------------------------------------------------
-- orders  <- data/olist_orders_dataset.csv
-- one row per order, plus the target and the two delay flags used everywhere
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS orders;
CREATE TABLE orders (
    order_id                      TEXT PRIMARY KEY,
    customer_id                   TEXT NOT NULL REFERENCES customers(customer_id),
    order_status                  TEXT,       -- delivered, shipped, canceled, ...
    order_purchase_timestamp      TIMESTAMP,
    order_approved_at             TIMESTAMP,
    order_delivered_carrier_date  TIMESTAMP,
    order_delivered_customer_date TIMESTAMP,
    order_estimated_delivery_date TIMESTAMP,
    delivery_days                 INTEGER,    -- delivered - purchased, in days (the modelling target)
    delay_days                    INTEGER,    -- delivered - estimated, in days (negative = early)
    is_late                       INTEGER,    -- 1 when delay_days > 0, else 0
    purchase_month                TEXT        -- 'YYYY-MM'
);
CREATE INDEX idx_orders_status ON orders(order_status);
CREATE INDEX idx_orders_purchase_month ON orders(purchase_month);
CREATE INDEX idx_orders_customer ON orders(customer_id);

-- ---------------------------------------------------------------------------
-- order_items  <- data/olist_order_items_dataset.csv
-- one row per item; category is the English product category of that item
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS order_items;
CREATE TABLE order_items (
    order_id            TEXT NOT NULL REFERENCES orders(order_id),
    order_item_id       INTEGER NOT NULL,     -- 1..n inside the order
    product_id          TEXT,
    seller_id           TEXT,
    shipping_limit_date TIMESTAMP,
    price               REAL,                 -- item price, R$
    freight_value       REAL,                 -- freight charged for this item, R$
    category            TEXT,                 -- English category, 'unknown' when missing
    gross               REAL,                 -- price + freight_value
    PRIMARY KEY (order_id, order_item_id)
);
CREATE INDEX idx_items_product ON order_items(product_id);
CREATE INDEX idx_items_seller ON order_items(seller_id);
CREATE INDEX idx_items_category ON order_items(category);

-- ---------------------------------------------------------------------------
-- payments  <- data/olist_order_payments_dataset.csv
-- one row per payment record; an order can pay with several types/vouchers
-- 'not_defined' rows and zero-value non-voucher rows are removed
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS payments;
CREATE TABLE payments (
    order_id             TEXT NOT NULL REFERENCES orders(order_id),
    payment_sequential   INTEGER NOT NULL,
    payment_type         TEXT,                -- credit_card, boleto, voucher, debit_card
    payment_installments INTEGER,
    payment_value        REAL,                -- R$
    PRIMARY KEY (order_id, payment_sequential)
);

-- ---------------------------------------------------------------------------
-- reviews  <- data/olist_order_reviews_dataset.csv
-- deduplicated to the latest review per order
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS reviews;
CREATE TABLE reviews (
    order_id    TEXT PRIMARY KEY REFERENCES orders(order_id),
    review_score INTEGER,                     -- 1..5
    has_comment  INTEGER                      -- 1 when the customer left a message
);

-- ---------------------------------------------------------------------------
-- products  <- data/olist_products_dataset.csv + product_category_name_translation.csv
-- the raw columns product_name_lenght / product_description_lenght are renamed
-- to *_length, and category holds the English name (Portuguese when untranslated)
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS products;
CREATE TABLE products (
    product_id                    TEXT PRIMARY KEY,
    product_category_name         TEXT,
    product_name_length           INTEGER,
    product_description_length    INTEGER,
    product_photos_qty            INTEGER,
    product_weight_g              INTEGER,
    product_length_cm             INTEGER,
    product_height_cm             INTEGER,
    product_width_cm              INTEGER,
    product_category_name_english TEXT,
    category                      TEXT
);

-- ---------------------------------------------------------------------------
-- sellers  <- data/olist_sellers_dataset.csv
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS sellers;
CREATE TABLE sellers (
    seller_id              TEXT PRIMARY KEY,
    seller_zip_code_prefix INTEGER,
    seller_city            TEXT,
    seller_state           TEXT
);

-- ---------------------------------------------------------------------------
-- geo  <- data/olist_geolocation_dataset.csv
-- collapsed to one centroid per zip-code prefix
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS geo;
CREATE TABLE geo (
    geolocation_zip_code_prefix INTEGER PRIMARY KEY,
    lat                         REAL,
    lng                         REAL
);

-- ---------------------------------------------------------------------------
-- orders_master  <- the wide table the modelling notebooks start from
-- one row per order: orders + customers + item aggregate + payment aggregate + review
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS orders_master;
CREATE TABLE orders_master (
    order_id                      TEXT PRIMARY KEY,
    customer_id                   TEXT,
    order_status                  TEXT,
    order_purchase_timestamp      TIMESTAMP,
    order_approved_at             TIMESTAMP,
    order_delivered_carrier_date  TIMESTAMP,
    order_delivered_customer_date TIMESTAMP,
    order_estimated_delivery_date TIMESTAMP,
    delivery_days                 INTEGER,
    delay_days                    INTEGER,
    is_late                       INTEGER,
    purchase_month                TEXT,
    customer_unique_id            TEXT,
    customer_zip_code_prefix      INTEGER,
    customer_city                 TEXT,
    customer_state                TEXT,
    n_items                       INTEGER,
    items_value                   REAL,        -- sum of item prices
    freight                       REAL,        -- sum of freight
    n_sellers                     INTEGER,
    top_category                  TEXT,        -- dominant category of the order
    payment_value                 REAL,        -- sum of payments
    n_payments                    INTEGER,
    max_installments              INTEGER,
    main_payment                  TEXT,        -- most used payment type of the order
    used_voucher                  INTEGER,
    review_score                  INTEGER,
    has_comment                   INTEGER
);
CREATE INDEX idx_master_status ON orders_master(order_status);
