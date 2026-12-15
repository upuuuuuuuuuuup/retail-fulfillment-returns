# 数据字典：九张非库存表

更新日期：2026-12-15

## 1. 数据范围

当前已完成并导入 MySQL 的九张非库存表：

| 表名 | 行数 | 列数 | 数据粒度 |
|---|---:|---:|---|
| `raw_products` | 5,000 | 12 | 一行一个商品 |
| `raw_stores` | 150 | 12 | 一行一个门店 |
| `raw_customers` | 4,000 | 16 | 一行一个客户 |
| `raw_ecommerce_orders` | 50,000 | 9 | 一行一笔电商订单 |
| `raw_ecommerce_order_items` | 115,262 | 6 | 一行一个电商订单商品 |
| `raw_fulfillment` | 47,559 | 9 | 一行一笔未取消订单的履约记录 |
| `raw_returns` | 23,185 | 10 | 一行一个退货商品 |
| `raw_pos_transactions` | 80,000 | 6 | 一行一笔线下 POS 交易 |
| `raw_pos_transaction_items` | 228,958 | 6 | 一行一个线下交易商品 |

数据来源为 GitHub 公开零售数据生成器 `vbalalian/retail-data-generator`，使用固定随机种子生成，属于模拟数据。

库存快照表 `raw_inventory_snapshots` 约 699 万行，暂不直接导入，后续单独聚合处理。

## 2. 表关系

```text
raw_stores
   │ 1
   ├─────────────── N raw_customers.preferred_store_id
   └─────────────── N raw_pos_transactions.store_id

raw_customers
   │ 1
   ├─────────────── N raw_ecommerce_orders.customer_id
   ├─────────────── N raw_returns.customer_id（可为空）
   └─────────────── N raw_pos_transactions.customer_id（可为空）

raw_ecommerce_orders
   │ 1
   ├─────────────── N raw_ecommerce_order_items.order_id
   └─────────────── 1 raw_fulfillment.order_id

raw_pos_transactions
   │ 1
   └─────────────── N raw_pos_transaction_items.transaction_id

raw_products
   ├─────────────── N raw_ecommerce_order_items.product_id
   ├─────────────── N raw_pos_transaction_items.product_id
   └─────────────── N raw_returns.product_id
```

- 一笔电商订单可以包含多个订单商品。
- 一笔未取消电商订单对应一条履约记录。
- 一个门店可以对应多个偏好客户和多笔 POS 交易。
- 一个客户可以对应多笔电商订单、退货和 POS 交易。
- 一笔 POS 交易可以包含多个 POS 交易商品。
- 一个商品会出现在订单商品、POS 交易商品和退货记录中。
- `raw_returns.original_transaction_type + original_transaction_id` 是多态关联，不能直接建立一个普通外键。
- 除已声明允许为空的客户外键外，其余关联覆盖率均为 100%。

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
- 相关字段：`customer_id → raw_customers.id`。
- 下游关联：
  - `raw_ecommerce_order_items.order_id → raw_ecommerce_orders.id`
  - `raw_fulfillment.order_id → raw_ecommerce_orders.id`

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

## 6. `raw_stores` 门店维度表

### 6.1 表定义

- 数据粒度：一行一个门店。
- 主键：`id`。
- 下游关联：
  - `raw_customers.preferred_store_id → raw_stores.id`
  - `raw_pos_transactions.store_id → raw_stores.id`

### 6.2 字段说明

| 字段 | 建议类型 | 业务含义 | 使用说明 |
|---|---|---|---|
| `id` | INT | 门店主键 | 唯一识别门店 |
| `name` | VARCHAR | 门店名称 | 名称可能重复，不能代替主键 |
| `address` | VARCHAR | 门店地址 | 门店基础信息 |
| `city` | VARCHAR | 城市 | 城市分析 |
| `state` | VARCHAR | 州/地区代码 | 地区分析 |
| `zip` | VARCHAR | 邮政编码 | 必须以文本保存，保留前导零 |
| `latitude` | DECIMAL | 纬度 | 地理分析 |
| `longitude` | DECIMAL | 经度 | 地理分析，可为负数 |
| `store_type` | VARCHAR | 门店类型 | Flagship、Standard、Outlet |
| `region` | VARCHAR | 所属区域 | 区域经营分析 |
| `square_footage` | INT | 门店面积 | 门店规模分析 |
| `opening_date` | DATE | 开业日期 | 门店生命周期分析 |

### 6.3 数据质量结论

- 总行数：150。
- 主键重复数：0。
- 门店名称不是唯一键，分析时使用 `id`。
- 纬度、经度、面积异常数均为 0。
- 所有门店均可作为客户和 POS 交易的有效引用对象。

## 7. `raw_customers` 客户维度表

### 7.1 表定义

- 数据粒度：一行一个客户。
- 主键：`id`。
- 唯一约束：`email`。
- 外键：`preferred_store_id → raw_stores.id`，允许为空。
- 下游关联：
  - `raw_ecommerce_orders.customer_id → raw_customers.id`
  - `raw_returns.customer_id → raw_customers.id`
  - `raw_pos_transactions.customer_id → raw_customers.id`

### 7.2 字段说明

| 字段 | 建议类型 | 业务含义 | 使用说明 |
|---|---|---|---|
| `id` | INT | 客户主键 | 唯一识别客户 |
| `first_name` | VARCHAR | 名 | 展示用途 |
| `last_name` | VARCHAR | 姓 | 展示用途 |
| `email` | VARCHAR | 邮箱 | 唯一业务标识 |
| `signup_date` | DATE | 注册日期 | 新客和生命周期分析 |
| `gender` | VARCHAR | 性别 | 客户画像 |
| `age` | INT | 年龄 | 年龄段分析 |
| `address` | VARCHAR | 街道地址 | 客户基础信息 |
| `city` | VARCHAR | 城市 | 地区分析 |
| `state` | VARCHAR | 州/地区 | 地区分析 |
| `zip` | VARCHAR | 邮编 | 保留前导零 |
| `channel_preference` | VARCHAR | 渠道偏好 | Online、In-store、Both |
| `loyalty_tier` | VARCHAR | 会员等级 | 会员分层分析 |
| `status` | VARCHAR | 客户状态 | Active、Inactive、Churned 等 |
| `traffic_source` | VARCHAR | 获客来源 | 渠道和客户质量分析 |
| `preferred_store_id` | INT | 偏好门店 | 可为空，关联门店表 |

### 7.3 数据质量结论

- 总行数：4,000。
- 唯一客户数：4,000。
- 唯一且非空邮箱数：4,000。
- `preferred_store_id` 空值：1,189，表示没有偏好门店。
- 非空偏好门店无法匹配数：0。
- 非法年龄数：0。

### 7.4 分析注意事项

- 没有偏好门店时保持 `NULL`，不能填成 `0`。
- 分析全部客户时使用 `LEFT JOIN raw_stores`。
- 只分析有偏好门店的客户时，再过滤 `preferred_store_id IS NOT NULL` 或使用 `INNER JOIN`。
- 客户层面的复购、留存和 RFM 必须基于客户主键关联订单，不能根据姓名或邮箱猜测。

## 8. `raw_fulfillment` 订单履约表

### 8.1 表定义

- 数据粒度：一行一笔未取消电商订单的履约记录。
- 主键：`id`。
- 外键：`order_id → raw_ecommerce_orders.id`。
- 唯一关系：`order_id` 唯一，一笔未取消订单最多一条履约记录。

### 8.2 字段说明

| 字段 | 建议类型 | 业务含义 | 使用说明 |
|---|---|---|---|
| `id` | INT | 履约主键 | 唯一识别履约记录 |
| `order_id` | INT | 订单编号 | 关联电商订单，且唯一 |
| `ship_date` | DATETIME | 发货时间 | 计算发货时长 |
| `estimated_delivery_date` | DATETIME | 承诺送达时间 | 准时判断基准 |
| `actual_delivery_date` | DATETIME | 实际送达时间 | 尚未送达时为空 |
| `carrier` | VARCHAR | 承运商 | UPS、FedEx、USPS、DHL |
| `tracking_number` | VARCHAR | 物流单号 | 履约记录标识 |
| `status` | VARCHAR | 履约状态 | Delivered、Shipped、Pending |
| `is_on_time` | TINYINT | 是否准时 | `1` 准时、`0` 未准时、`NULL` 无法判断 |

### 8.3 数据质量结论

- 总行数：47,559。
- 唯一主键数：47,559。
- 唯一订单数：47,559。
- 履约到订单无法匹配数：0。
- `actual_delivery_date` 空值：317。
- `is_on_time` 空值：317。
- `is_on_time` 分布：`1` 为 45,052；`0` 为 2,190；`NULL` 为 317。
- 发货早于下单：0。
- 准时标识与日期判断不一致：0。
- **时间倒置异常：4,395 条记录的 `actual_delivery_date < ship_date`。**

### 8.4 异常处理规则

- 原始表保留 4,395 条异常，不直接删除。
- 后续事实表增加履约时间有效性标记。
- 当 `actual_delivery_date < ship_date` 时，履约时长置为 `NULL`，不得计算负时长。
- 均值和 P90 分析只纳入有效履约时长的记录。
- 报告必须披露排除数量和占比：4,395 / 47,559 = 9.24%。
- `actual_delivery_date IS NULL` 与 `is_on_time IS NULL` 表示尚未送达，不作为“超时”处理。

## 9. `raw_returns` 退货表

### 9.1 表定义

- 数据粒度：一行一个退货商品。
- 主键：`id`。
- 外键：
  - `product_id → raw_products.id`
  - `customer_id → raw_customers.id`，允许为空。
- 原交易关联：`original_transaction_type + original_transaction_id` 为多态关联。

### 9.2 字段说明

| 字段 | 建议类型 | 业务含义 | 使用说明 |
|---|---|---|---|
| `id` | BIGINT | 退货记录主键 | 唯一识别一条退货商品 |
| `original_transaction_type` | VARCHAR | 原交易类型 | `pos` 或 `ecommerce` |
| `original_transaction_id` | BIGINT | 原交易编号 | 电商时为订单编号，POS 时为交易编号 |
| `product_id` | INT | 商品编号 | 关联商品表 |
| `customer_id` | INT | 客户编号 | 可为空 |
| `return_date` | DATE | 退货日期 | 退货时间分析 |
| `reason` | VARCHAR | 退货原因 | Defective、Changed mind 等 |
| `refund_amount` | DECIMAL | 退款金额 | 退货损失分析 |
| `return_channel` | VARCHAR | 退货渠道 | In-store 或 Mail |
| `condition` | VARCHAR | 商品状况 | New、Opened、Damaged、Used |

### 9.3 数据质量结论

- 总行数：23,185。
- POS 退货：15,319。
- 电商退货：7,866。
- `customer_id` 空值：4,590。
- 非空客户的无法匹配数：0。
- `product_id` 无法匹配数：0。
- 原交易类型、原交易编号、商品和退款金额异常数：0。

### 9.4 分析注意事项

- 不能用 `original_transaction_id` 直接做单一外键，必须结合 `original_transaction_type`。
- 客户为空时仍可进行商品和退货原因分析，但不能归因到具体客户。
- 退货发生在交易之后，需防止最新周期因退货滞后而低估。

## 10. `raw_pos_transactions` 线下交易表

### 10.1 表定义

- 数据粒度：一行一笔线下 POS 交易。
- 主键：`id`。
- 外键：
  - `store_id → raw_stores.id`
  - `customer_id → raw_customers.id`，允许为空。

### 10.2 字段说明

| 字段 | 建议类型 | 业务含义 | 使用说明 |
|---|---|---|---|
| `id` | INT | POS 交易主键 | 唯一识别线下交易 |
| `store_id` | INT | 交易门店 | 关联门店表 |
| `customer_id` | INT | 客户编号 | 部分交易未识别客户 |
| `transaction_date` | DATETIME | 交易时间 | 时间趋势分析 |
| `payment_method` | VARCHAR | 支付方式 | Cash、Debit、Credit 等 |
| `employee_id` | INT | 经办员工编号 | 线下运营分析 |

### 10.3 数据质量结论

- 总行数：80,000。
- 唯一主键数：80,000。
- `store_id` 无法匹配数：0。
- `customer_id` 空值：24,051。
- 非空客户无法匹配数：0。
- 交易时间空值：0。
- 员工编号异常数：0。

### 10.4 分析注意事项

- 客户为空时仍可按门店、时间、支付方式分析交易，但不能进入客户级复购和 RFM。
- 交易主表不存商品金额，销售额必须从 `raw_pos_transaction_items` 计算。

## 11. `raw_pos_transaction_items` 线下交易商品表

### 11.1 表定义

- 数据粒度：一行一个线下交易商品。
- 主键：`id`。
- 外键：
  - `transaction_id → raw_pos_transactions.id`
  - `product_id → raw_products.id`
- 与 POS 交易关系：多对一。

### 11.2 字段说明

| 字段 | 建议类型 | 业务含义 | 使用说明 |
|---|---|---|---|
| `id` | BIGINT | 交易商品主键 | 唯一识别交易中的商品行 |
| `transaction_id` | INT | 所属 POS 交易 | 关联交易主表 |
| `product_id` | INT | 商品编号 | 关联商品表 |
| `quantity` | INT | 购买数量 | 销量和成本计算 |
| `unit_price` | DECIMAL | 实际成交单价 | 销售额计算 |
| `discount_amount` | DECIMAL | 折扣金额 | 计算净销售额 |

### 11.3 计算口径

```text
pos_net_sales = unit_price × quantity - discount_amount
pos_item_cost = raw_products.cost × quantity
pos_gross_profit = pos_net_sales - pos_item_cost
```

### 11.4 数据质量结论

- 总行数：228,958。
- 主键重复数：0。
- 交易外键、商品外键无法匹配数均为 0。
- 非正数量、非正单价、负折扣、折扣超过金额均为 0。
- 有商品记录的 POS 交易：80,000。
- 包含多个商品的 POS 交易：61,594。
- 单笔交易最多商品记录数：12。

### 11.5 一对多关系检查

- POS 交易数必须从 `raw_pos_transactions` 或 `COUNT(DISTINCT transaction_id)` 计算。
- POS 销售额和毛利必须在 POS 交易商品粒度计算。
- 不可把关联后展开的商品行数当作交易数。

## 12. 已确认的数据质量规则

1. 九张非库存表主键均唯一。
2. 订单商品到订单、订单商品到商品均能完整关联。
3. 客户、门店、POS 交易和 POS 交易商品的外键关联均为 100%。
4. 商品成本和售价均为正数。
5. 实际成交价格和购买数量均为正数。
6. 折扣金额不超过商品成交金额。
7. 布尔字段 `is_hero_sku` 和 `is_on_time` 已转换为 MySQL 的 `0/1`。
8. `is_on_time`、`actual_delivery_date`、退货客户和部分 POS 客户的空值有明确业务含义，不得填成 0。
9. 电商订单与订单商品、POS 交易与交易商品均为一对多关系。
10. 所有层级汇总必须明确数据粒度，避免金额重复计算。
11. 履约表存在 4,395 条实际送达早于发货的时间倒置记录，后续事实表应标记并在履约时长计算中排除。

## 13. 待补充内容

后续单独聚合并分析库存快照：

- `inventory_snapshots`
- 库存覆盖天数
- 补货点以下商品
- 在途库存与积压风险
