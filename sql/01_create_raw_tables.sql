CREATE DATABASE IF NOT EXISTS retail_analytics;
Use retail_analytics;
select  DATABASE();
CREATE TABLE IF NOT EXISTS raw_products (
    id INT PRIMARY KEY,
    name VARCHAR(255),
    sku VARCHAR(100),
    category VARCHAR(100),
    subcategory VARCHAR(100),
    brand VARCHAR(255),
    cost DECIMAL(12, 2),
    retail_price DECIMAL(12, 2),
    weight_oz DECIMAL(10, 2),
    is_hero_sku TINYINT(1),
    status VARCHAR(50),
    launch_date DATE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


CREATE TABLE IF NOT EXISTS raw_ecommerce_orders (
    id INT PRIMARY KEY,
    customer_id INT,
    order_date DATETIME,
    status VARCHAR(50),
    shipping_address_city VARCHAR(100),
    shipping_address_state VARCHAR(20),
    channel VARCHAR(50),
    shipping_method VARCHAR(50),
    shipping_cost DECIMAL(12, 2)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


CREATE TABLE IF NOT EXISTS raw_ecommerce_order_items (
    id BIGINT PRIMARY KEY,
    order_id INT,
    product_id INT,
    quantity INT,
    unit_price DECIMAL(12, 2),
    discount_amount DECIMAL(12, 2)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;






show tables from retail_analytics;
DESCRIBE retail_analytics.raw_products;
DESCRIBE retail_analytics.raw_ecommerce_orders;
DESCRIBE retail_analytics.raw_ecommerce_order_items;

select table_name,column_name,data_type,is_nullable,column_key
from information_schema.columns
WHERE TABLE_SCHEMA = 'retail_analytics'
and  table_name in (
      'raw_products',
      'raw_ecommerce_orders',
      'raw_ecommerce_order_items')
      order by table_name,ordinal_position;

SELECT 'raw_products' AS table_name, COUNT(*) AS row_count
FROM retail_analytics.raw_products
union all  
select 'raw_ecommerce_orders',count(*) from retail_analytics.raw_ecommerce_orders
union all 
select 'raw_ecommerce_order_items',count(*) from retail_analytics.raw_ecommerce_order_items
;
SELECT id, COUNT(*) AS duplicate_count
FROM retail_analytics.raw_products
GROUP BY id
HAVING COUNT(*) > 1;
SELECT id, COUNT(*) AS duplicate_count
FROM retail_analytics.raw_ecommerce_orders
GROUP BY id
HAVING COUNT(*) > 1;
SELECT id, COUNT(*) AS duplicate_count
FROM retail_analytics.raw_ecommerce_orders
GROUP BY id
HAVING COUNT(*) > 1;
select * from retail_analytics.raw_products
limit 10;
SELECT *
FROM retail_analytics.raw_ecommerce_orders
LIMIT 10;
SELECT *
FROM retail_analytics.raw_ecommerce_order_items
LIMIT 10;




