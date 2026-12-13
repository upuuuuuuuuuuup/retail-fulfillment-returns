# 数据字典：三张核心表

更新日期：2026-12-13

## 1. 数据范围

当前已完成并导入 MySQL 的三张核心表：

| 表名 | 行数 | 列数 | 数据粒度 |
|---|---:|---:|---|
| `raw_products` | 5,000 | 12 | 一行一个商品 |
| `raw_ecommerce_orders` | 50,000 | 9 | 一行一笔电商订单 |
| `raw_ecommerce_order_items` | 115,262 | 6 | 一行一个电商订单商品 |

数据来源为 GitHub 公开零售数据生成器 `vbalalian/retail-data-generator`，使用固定随机种子生成，属于模拟数据。

## 2. 表关系

```text
raw_ecommerce_orders
        1
        │
        │ order_id
        ▼
        N
raw_ecommerce_order_items
        N
        │
        │ product_id
        ▼
        1
raw_products
```

- 一笔订单可以包含多个订单商品。
- 一个商品可以出现在多个订单商品记录中。
- `raw_ecommerce_order_items` 是订单与商品之间的多对多明细所展开的订单商品事实表。
- 所有 `order_id` 和 `product_id` 均能匹配到对应主表，关联覆盖率为 100%。

## 3. `raw_products` 商品维度表

### 3.1 表定义

- 数据粒度：一行一个商品。
- 主键：`id`。
- 外键：无。
- 下游关联：
  - `raw_ecommerce_order_items.product_id → raw_products.id`

### 3.2 字段说明

| 字段 | 建议类型 | 业务含义 | 使用说明 |
|---|---|---|---|
| `id` | INT | 商品主键 | 唯一识别商品 |
| `name` | VARCHAR | 商品名称 | 用于展示和商品维度分析 |
| `sku` | VARCHAR | 商品 SKU | 商品识别与库存分析 |
| `category` | VARCHAR | 商品一级品类 | 品类销售、毛利和退货分析 |
| `subcategory` | VARCHAR | 商品二级品类 | 品类下钻 |
| `brand` | VARCHAR | 品牌 | 品牌表现分析 |
| `cost` | DECIMAL | 单位商品成本 | 与订单商品数量相乘计算销售成本 |
| `retail_price` | DECIMAL | 标准零售价格 | 标准售价参考，不等同于实际成交价 |
| `weight_oz` | DECIMAL | 商品重量（盎司） | 可用于物流和包装风险分析 |
| `is_hero_sku` | TINYINT | 是否重点商品 | `1` 为重点商品，`0` 为普通商品 |
| `status` | VARCHAR | 商品状态 | 在售、停售等状态分析 |
| `launch_date` | DATE | 商品上架日期 | 商品生命周期分析 |

### 3.3 数据质量结论

- 总行数：5,000。
- 唯一主键数：5,000。
- 主键重复数：0。
- `cost` 非正数记录：0。
- `retail_price` 非正数记录：0。
- `retail_price < cost` 记录：0。
- `is_hero_sku` 非法值：0。
- 重点商品数量：25。
- 非重点商品数量：4,975。

### 3.4 分析注意事项

- `retail_price` 是标准零售价，不能直接作为实际销售额。
- 实际成交金额需要使用 `raw_ecommerce_order_items.unit_price`。
- 毛利必须关联订单商品表计算。

## 4. `raw_ecommerce_orders` 订单表

### 4.1 表定义

- 数据粒度：一行一笔电商订单。
- 主键：`id`。
- 相关字段：`customer_id` 指向客户表；当前客户表尚未导入。
- 下游关联：
  - `raw_ecommerce_order_items.order_id → raw_ecommerce_orders.id`
  - `fulfillment.order_id → raw_ecommerce_orders.id`，待履约表导入。

### 4.2 字段说明

| 字段 | 建议类型 | 业务含义 | 使用说明 |
|---|---|---|---|
| `id` | INT | 订单主键 | 唯一识别一笔订单 |
| `customer_id` | INT | 客户编号 | 关联客户表并计算复购、留存和 RFM |
| `order_date` | DATETIME | 下单时间 | 月度经营、时间趋势和 cohort 分析 |
| `status` | VARCHAR | 订单状态 | 判断有效订单、退货和取消情况 |
| `shipping_address_city` | VARCHAR | 收货城市 | 地区维度分析 |
| `shipping_address_state` | VARCHAR | 收货州/地区 | 地区对比和配送风险分析 |
| `channel` | VARCHAR | 下单渠道 | Web、移动端等渠道分析 |
| `shipping_method` | VARCHAR | 配送方式 | Standard、Express、Next-day 等 |
| `shipping_cost` | DECIMAL | 配送费用 | 履约成本和免运费策略分析 |

### 4.3 订单状态分布

| 状态 | 订单数 |
|---|---:|
| Delivered | 42,191 |
| Returned | 5,051 |
| Cancelled | 2,441 |
| Shipped | 211 |
| Pending | 106 |

### 4.4 数据质量结论

- 总行数：50,000。
- 唯一主键数：50,000。
- 主键重复数：0。
- `customer_id` 缺失数：0。
- `order_date` 缺失数：0。
- 空订单状态数：0。
- 负配送费记录：0。
- 最早下单时间：2023-01-01。
- 最晚下单时间：2026-12-10。

### 4.5 分析注意事项

- 最新周期可能受数据完整性和退货滞后影响。
- 订单状态为 `Cancelled` 的订单不进入履约分析。
- `Returned` 状态不能直接替代退货商品金额，退货损失需结合退货表。
- 订单层级可用于计算订单数、购买用户数和客单价，但商品金额应在订单商品粒度计算。

## 5. `raw_ecommerce_order_items` 订单商品事实表

### 5.1 表定义

- 数据粒度：一行一个订单商品。
- 主键：`id`。
- 外键：
  - `order_id → raw_ecommerce_orders.id`
  - `product_id → raw_products.id`
- 与订单关系：多对一。
- 与商品关系：多对一。

### 5.2 字段说明

| 字段 | 建议类型 | 业务含义 | 使用说明 |
|---|---|---|---|
| `id` | BIGINT | 订单商品主键 | 唯一识别订单中的一条商品记录 |
| `order_id` | INT | 订单编号 | 关联订单表 |
| `product_id` | INT | 商品编号 | 关联商品表 |
| `quantity` | INT | 购买数量 | 销量、成本和件均分析 |
| `unit_price` | DECIMAL | 实际成交单价 | 销售额计算 |
| `discount_amount` | DECIMAL | 折扣金额 | 计算净销售金额 |

### 5.3 计算口径

订单商品净销售额：

```text
net_sales = unit_price × quantity - discount_amount
```

订单商品成本：

```text
item_cost = raw_products.cost × quantity
```

订单商品毛利：

```text
gross_profit = net_sales - item_cost
```

### 5.4 数据质量结论

- 总行数：115,262。
- 唯一主键数：115,262。
- 主键重复数：0。
- `order_id` 无法匹配订单表的行数：0。
- `product_id` 无法匹配商品表的行数：0。
- 关联覆盖率：100%。
- 非正购买数量：0。
- 非正成交单价：0。
- 负折扣金额：0。
- 折扣超过商品金额：0。

### 5.5 一对多关系检查

- 有订单商品记录的订单数：50,000。
- 包含多个商品的订单数：32,251。
- 单笔订单最多订单商品记录数：10。

### 5.6 分析注意事项

- 计算订单数时使用订单表或 `COUNT(DISTINCT order_id)`。
- 直接对订单商品行求和会得到商品销售额，而不是订单数。
- 订单信息与订单商品明细关联后，订单级字段会在多条商品行中重复。
- 不可直接把订单表与商品明细关联后的行数当作订单数。

## 6. 已确认的数据质量规则

1. 三张核心表主键唯一。
2. 订单商品到订单、订单商品到商品均能完整关联。
3. 商品成本和售价均为正数。
4. 实际成交价格和购买数量均为正数。
5. 折扣金额不超过商品成交金额。
6. 布尔字段 `is_hero_sku` 已转换为 MySQL 可识别的 `0/1`。
7. 订单与订单商品为一对多关系。
8. 所有层级汇总必须明确数据粒度，避免销售额重复计算。

## 7. 待补充内容

后续导入以下表后继续更新本字典：

- `raw_customers`
- `raw_stores`
- `raw_fulfillment`
- `raw_returns`
- `raw_pos_transactions`
- `raw_pos_transaction_items`
- `raw_inventory_snapshots`
