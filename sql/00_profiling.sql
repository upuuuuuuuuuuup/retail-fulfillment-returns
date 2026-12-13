-- 全渠道零售项目：三张核心表基础数据探查
-- 使用方式：在 DBeaver 中逐段执行并记录结果。

USE retail_analytics;


-- ============================================================
-- 1. 型：查看字段结构
-- ============================================================

DESCRIBE retail_analytics.raw_products;
DESCRIBE retail_analytics.raw_ecommerce_orders;
DESCRIBE retail_analytics.raw_ecommerce_order_items;


-- ============================================================
-- 2. 行：三张表总行数
-- 预期：5000、50000、115262
-- ============================================================

SELECT 'raw_products' AS table_name, COUNT(*) AS row_count
FROM retail_analytics.raw_products

UNION ALL

SELECT 'raw_ecommerce_orders', COUNT(*)
FROM retail_analytics.raw_ecommerce_orders

UNION ALL

SELECT 'raw_ecommerce_order_items', COUNT(*)
FROM retail_analytics.raw_ecommerce_order_items;


-- ============================================================
-- 3. 键：主键重复检查
-- 预期：每条查询返回 0 行
-- ============================================================

SELECT id, COUNT(*) AS duplicate_count
FROM retail_analytics.raw_products
GROUP BY id
HAVING COUNT(*) > 1;

SELECT id, COUNT(*) AS duplicate_count
FROM retail_analytics.raw_ecommerce_orders
GROUP BY id
HAVING COUNT(*) > 1;

SELECT id, COUNT(*) AS duplicate_count
FROM retail_analytics.raw_ecommerce_order_items
GROUP BY id
HAVING COUNT(*) > 1;


-- ============================================================
-- 4. 空与异：商品表
-- 记：价、本、标
-- ============================================================

SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT id) AS distinct_ids,
    SUM(id IS NULL) AS null_id,
    SUM(name IS NULL OR name = '') AS empty_name,
    SUM(sku IS NULL OR sku = '') AS empty_sku,
    SUM(cost <= 0) AS invalid_cost,
    SUM(retail_price <= 0) AS invalid_retail_price,
    SUM(retail_price < cost) AS price_below_cost,
    SUM(is_hero_sku IS NULL OR is_hero_sku NOT IN (0, 1)) AS invalid_flag
FROM retail_analytics.raw_products;


-- ============================================================
-- 5. 空与异：订单表
-- 记：客、时、状、费
-- ============================================================

SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT id) AS distinct_ids,
    SUM(id IS NULL) AS null_id,
    SUM(customer_id IS NULL) AS null_customer_id,
    SUM(order_date IS NULL) AS null_order_date,
    SUM(status IS NULL OR status = '') AS empty_status,
    SUM(shipping_cost < 0) AS invalid_shipping_cost,
    MIN(order_date) AS first_order_time,
    MAX(order_date) AS last_order_time
FROM retail_analytics.raw_ecommerce_orders;

SELECT status, COUNT(*) AS order_count
FROM retail_analytics.raw_ecommerce_orders
GROUP BY status
ORDER BY order_count DESC;


-- ============================================================
-- 6. 空与异：订单商品表
-- 记：双键、量、价、折
-- ============================================================

SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT id) AS distinct_ids,
    SUM(id IS NULL) AS null_id,
    SUM(order_id IS NULL) AS null_order_id,
    SUM(product_id IS NULL) AS null_product_id,
    SUM(quantity <= 0) AS invalid_quantity,
    SUM(unit_price <= 0) AS invalid_unit_price,
    SUM(discount_amount < 0) AS negative_discount,
    SUM(discount_amount > unit_price * quantity) AS discount_too_large
FROM retail_analytics.raw_ecommerce_order_items;


-- ============================================================
-- 7. 联：订单商品 → 订单
-- 预期 unmatched_rows = 0，coverage_pct = 100
-- ============================================================

SELECT
    COUNT(*) AS total_rows,
    SUM(o.id IS NULL) AS unmatched_rows,
    ROUND(100 * (1 - SUM(o.id IS NULL) / COUNT(*)), 2) AS coverage_pct
FROM retail_analytics.raw_ecommerce_order_items oi
LEFT JOIN retail_analytics.raw_ecommerce_orders o
    ON oi.order_id = o.id;


-- ============================================================
-- 8. 联：订单商品 → 商品
-- 预期 unmatched_rows = 0，coverage_pct = 100
-- ============================================================

SELECT
    COUNT(*) AS total_rows,
    SUM(p.id IS NULL) AS unmatched_rows,
    ROUND(100 * (1 - SUM(p.id IS NULL) / COUNT(*)), 2) AS coverage_pct
FROM retail_analytics.raw_ecommerce_order_items oi
LEFT JOIN retail_analytics.raw_products p
    ON oi.product_id = p.id;


-- ============================================================
-- 9. 联：订单与订单商品的一对多关系
-- 当前预期：50000 笔订单有商品，32251 笔多商品订单，最多 10 条
-- ============================================================

SELECT
    COUNT(*) AS orders_with_items,
    SUM(item_count > 1) AS multi_item_orders,
    MAX(item_count) AS max_items_per_order
FROM (
    SELECT
        order_id,
        COUNT(*) AS item_count
    FROM retail_analytics.raw_ecommerce_order_items
    GROUP BY order_id
) t;


-- ============================================================
-- 10. 查看三表关联后的订单明细
-- ============================================================

SELECT
    o.id AS order_id,
    o.order_date,
    o.status,
    oi.id AS item_id,
    oi.product_id,
    p.name AS product_name,
    oi.quantity,
    oi.unit_price,
    oi.discount_amount
FROM retail_analytics.raw_ecommerce_orders o
JOIN retail_analytics.raw_ecommerce_order_items oi
    ON o.id = oi.order_id
JOIN retail_analytics.raw_products p
    ON oi.product_id = p.id
ORDER BY o.id, oi.id
LIMIT 20;
