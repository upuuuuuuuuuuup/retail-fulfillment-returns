from pathlib import Path

import pandas as pd


ROOT = Path(__file__).resolve().parents[1]
SOURCE_DIR = ROOT / "data" / "raw" / "generated"
OUTPUT_DIR = ROOT / "data" / "interim" / "csv"

OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

TABLES = [
    "products",
    "stores",
    "customers",
    "ecommerce_orders",
    "ecommerce_order_items",
    "fulfillment",
    "returns",
    "pos_transactions",
    "pos_transaction_items",
]

for table_name in TABLES:
    print(f"\n开始转换：{table_name}")

    # 1. 先读取 Parquet 数据
    df = pd.read_parquet(SOURCE_DIR / table_name)
    print("数据形状：", df.shape)

    # 2. 处理无法直接写入 MySQL 数字字段的布尔值
    if table_name == "products":
        df["is_hero_sku"] = (
            df["is_hero_sku"]
            .map({True: 1, False: 0, "True": 1, "False": 0})
            .fillna(0)
            .astype(int)
        )
    elif table_name == "customers":
        df["preferred_store_id"] = df["preferred_store_id"].astype("Int64")
    elif table_name == "fulfillment":
        df["is_on_time"] = (
            df["is_on_time"]
            .map({True: 1, False: 0, "True": 1, "False": 0})
            .astype("Int64")
        )

    # 3. 输出 CSV
    output_path = OUTPUT_DIR / f"{table_name}.csv"
    df.to_csv(output_path, index=False, encoding="utf-8-sig")

    print("已生成：", output_path)
    print(f"文件大小：{output_path.stat().st_size / 1024 / 1024:.2f} MB")

print("\n非库存表转换完成。")
