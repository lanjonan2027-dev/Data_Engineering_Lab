DROP SCHEMA IF EXISTS shopkart_oltp CASCADE;

CREATE SCHEMA shopkart_oltp;

CREATE TABLE shopkart_oltp.customers (
    customer_id VARCHAR(32),
    customer_unique_id VARCHAR(32),
    customer_zip_code_prefix VARCHAR(5),
    customer_city TEXT,
    customer_state CHAR(2)
);

CREATE TABLE shopkart_oltp.sellers (
    seller_id VARCHAR(32),
    seller_zip_code_prefix VARCHAR(5),
    seller_city TEXT,
    seller_state CHAR(2)
);

CREATE TABLE shopkart_oltp.product_category_translation (
    product_category_name TEXT,
    product_category_name_english TEXT
);

CREATE TABLE shopkart_oltp.products (
    product_id VARCHAR(32),
    product_category_name TEXT,
    product_name_lenght INTEGER,
    product_description_lenght INTEGER,
    product_photos_qty INTEGER,
    product_weight_g INTEGER,
    product_length_cm INTEGER,
    product_height_cm INTEGER,
    product_width_cm INTEGER
);

CREATE TABLE shopkart_oltp.orders (
    order_id VARCHAR(32),
    customer_id VARCHAR(32),
    order_status TEXT,
    order_purchase_timestamp TIMESTAMP,
    order_approved_at TIMESTAMP,
    order_delivered_carrier_date TIMESTAMP,
    order_delivered_customer_date TIMESTAMP,
    order_estimated_delivery_date TIMESTAMP
);

CREATE TABLE shopkart_oltp.order_items (
    order_id VARCHAR(32),
    order_item_id INTEGER,
    product_id VARCHAR(32),
    seller_id VARCHAR(32),
    shipping_limit_date TIMESTAMP,
    price NUMERIC(10,2),
    freight_value NUMERIC(10,2)
);

CREATE TABLE shopkart_oltp.order_payments (
    order_id VARCHAR(32),
    payment_sequential INTEGER,
    payment_type TEXT,
    payment_installments INTEGER,
    payment_value NUMERIC(10,2)
);

CREATE TABLE shopkart_oltp.order_reviews (
    review_id VARCHAR(32),
    order_id VARCHAR(32),
    review_score SMALLINT,
    review_comment_title TEXT,
    review_comment_message TEXT,
    review_creation_date TIMESTAMP,
    review_answer_timestamp TIMESTAMP
);

CREATE TABLE shopkart_oltp.geolocation (
    geolocation_id BIGINT GENERATED ALWAYS AS IDENTITY,
    geolocation_zip_code_prefix VARCHAR(5),
    geolocation_lat DOUBLE PRECISION,
    geolocation_lng DOUBLE PRECISION,
    geolocation_city TEXT,
    geolocation_state CHAR(2)
);
