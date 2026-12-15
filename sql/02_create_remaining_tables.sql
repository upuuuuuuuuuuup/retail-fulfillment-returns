-- 第 2 周：创建履约、退货和 POS 原始表
-- 前置条件：raw_products、raw_ecommerce_orders、raw_stores、raw_customers 已存在。

CREATE TABLE IF NOT EXISTS retail_analytics.raw_fulfillment (
    id INT PRIMARY KEY,
    order_id INT NOT NULL,
    ship_date DATETIME,
    estimated_delivery_date DATETIME,
    actual_delivery_date DATETIME NULL,
    carrier VARCHAR(50),
    tracking_number VARCHAR(100),
    status VARCHAR(50),
    is_on_time TINYINT(1) NULL,
    CONSTRAINT uq_fulfillment_order UNIQUE (order_id),
    CONSTRAINT fk_fulfillment_order
        FOREIGN KEY (order_id)
        REFERENCES retail_analytics.raw_ecommerce_orders(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


CREATE TABLE IF NOT EXISTS retail_analytics.raw_returns (
    id BIGINT PRIMARY KEY,
    original_transaction_type VARCHAR(20),
    original_transaction_id BIGINT,
    product_id INT,
    customer_id INT NULL,
    return_date DATE,
    reason VARCHAR(100),
    refund_amount DECIMAL(12, 2),
    return_channel VARCHAR(50),
    `condition` VARCHAR(50),
    CONSTRAINT fk_returns_product
        FOREIGN KEY (product_id)
        REFERENCES retail_analytics.raw_products(id),
    CONSTRAINT fk_returns_customer
        FOREIGN KEY (customer_id)
        REFERENCES retail_analytics.raw_customers(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


CREATE TABLE IF NOT EXISTS retail_analytics.raw_pos_transactions (
    id INT PRIMARY KEY,
    store_id INT,
    customer_id INT NULL,
    transaction_date DATETIME,
    payment_method VARCHAR(50),
    employee_id INT,
    CONSTRAINT fk_pos_tx_store
        FOREIGN KEY (store_id)
        REFERENCES retail_analytics.raw_stores(id),
    CONSTRAINT fk_pos_tx_customer
        FOREIGN KEY (customer_id)
        REFERENCES retail_analytics.raw_customers(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


CREATE TABLE IF NOT EXISTS retail_analytics.raw_pos_transaction_items (
    id BIGINT PRIMARY KEY,
    transaction_id INT NOT NULL,
    product_id INT NOT NULL,
    quantity INT,
    unit_price DECIMAL(12, 2),
    discount_amount DECIMAL(12, 2),
    CONSTRAINT fk_pos_item_tx
        FOREIGN KEY (transaction_id)
        REFERENCES retail_analytics.raw_pos_transactions(id),
    CONSTRAINT fk_pos_item_product
        FOREIGN KEY (product_id)
        REFERENCES retail_analytics.raw_products(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
