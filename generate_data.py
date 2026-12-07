"""Generate a deliberately imperfect e-commerce orders CSV for portfolio analysis."""

from __future__ import annotations

import argparse
import random
from pathlib import Path

import pandas as pd
from faker import Faker


ROW_COUNT = 5_000
DUPLICATE_COUNT = 150
OUTPUT_FILE = Path(__file__).with_name("ecommerce_raw_data.csv")

PRODUCTS = {
    "Electronics": {
        "Audio": ["Wireless Earbuds", "Bluetooth Speaker", "Noise-Cancelling Headphones"],
        "Computers": ["Laptop Stand", "Mechanical Keyboard", "USB-C Dock"],
        "Accessories": ["Phone Case", "Charging Cable", "Power Bank"],
    },
    "Home & Kitchen": {
        "Cookware": ["Nonstick Pan", "Chef Knife Set", "Cast-Iron Skillet"],
        "Storage": ["Glass Food Containers", "Closet Organizer", "Storage Basket"],
        "Decor": ["Table Lamp", "Throw Pillow", "Wall Clock"],
    },
    "Apparel": {
        "Footwear": ["Trail Sneakers", "Leather Loafers", "Running Shoes"],
        "Outerwear": ["Rain Jacket", "Wool Coat", "Puffer Vest"],
        "Basics": ["Cotton T-Shirt", "Denim Jeans", "Knit Sweater"],
    },
    "Beauty": {
        "Skincare": ["Daily Moisturizer", "Vitamin C Serum", "Gentle Cleanser"],
        "Haircare": ["Repair Shampoo", "Styling Brush", "Hydrating Conditioner"],
        "Makeup": ["Tinted Lip Balm", "Mascara", "Foundation"],
    },
    "Sports & Outdoors": {
        "Fitness": ["Yoga Mat", "Resistance Bands", "Adjustable Dumbbell"],
        "Camping": ["LED Lantern", "Insulated Bottle", "Compact Sleeping Bag"],
        "Cycling": ["Bike Helmet", "Water Bottle Cage", "Mini Floor Pump"],
    },
}

PRICE_RANGES = {
    "Electronics": (18.0, 620.0),
    "Home & Kitchen": (9.0, 260.0),
    "Apparel": (12.0, 210.0),
    "Beauty": (7.0, 125.0),
    "Sports & Outdoors": (10.0, 340.0),
}
SEGMENTS = ["Consumer", "Corporate", "Small Business"]
REGIONS = ["North", "South", "East", "West", "Central"]
STATUSES = ["Completed", "Returned", "Cancelled"]
STATUS_WEIGHTS = [0.86, 0.09, 0.05]


def _format_date(value: pd.Timestamp, style: int) -> str:
    """Render the same date in one of several intentionally inconsistent formats."""
    formats = ["%Y-%m-%d", "%m/%d/%Y", "%d-%b-%Y", "%Y/%m/%d"]
    return value.strftime(formats[style])


def generate_dataset(seed: int = 42, output_path: Path = OUTPUT_FILE) -> pd.DataFrame:
    """Create exactly 5,000 rows, of which 150 are exact copies of earlier rows."""
    random.seed(seed)
    Faker.seed(seed)
    fake = Faker()

    customer_ids = [f"CUST{i:05d}" for i in range(1, 1_401)]
    customer_segments = {
        customer_id: random.choices(SEGMENTS, weights=[0.68, 0.22, 0.10])[0]
        for customer_id in customer_ids
    }
    base_rows: list[dict[str, object]] = []

    for row_number in range(ROW_COUNT - DUPLICATE_COUNT):
        category = random.choice(list(PRODUCTS))
        sub_category = random.choice(list(PRODUCTS[category]))
        product = random.choice(PRODUCTS[category][sub_category])
        price_low, price_high = PRICE_RANGES[category]
        order_date = pd.Timestamp(fake.date_between(start_date="-3y", end_date="today"))
        discount: float | None = round(random.choices(
            [0.0, 0.05, 0.10, 0.15, 0.20, 0.30, 0.40],
            weights=[12, 12, 22, 18, 18, 13, 5],
        )[0], 2)
        region: str | None = random.choice(REGIONS)

        if random.random() < 0.04:
            discount = None
        if random.random() < 0.03:
            region = None
        customer_id = random.choice(customer_ids)

        base_rows.append(
            {
                "Order_ID": f"ORD{row_number + 1:06d}",
                "Order_Date": _format_date(order_date, random.randrange(4)),
                "Customer_ID": customer_id,
                "Customer_Segment": customer_segments[customer_id],
                "Region": region,
                "Category": category,
                "Sub_Category": sub_category,
                "Product_Name": product,
                "Quantity": random.choices([1, 2, 3, 4, 5, 6], weights=[42, 27, 16, 8, 5, 2])[0],
                "Unit_Price": round(random.uniform(price_low, price_high), 2),
                "Discount": discount,
                "Shipping_Cost": round(random.uniform(2.5, 24.0), 2),
                "Order_Status": random.choices(STATUSES, weights=STATUS_WEIGHTS)[0],
            }
        )

    duplicate_rows = random.sample(base_rows, DUPLICATE_COUNT)
    rows = base_rows + duplicate_rows
    random.shuffle(rows)
    frame = pd.DataFrame(rows)

    # Keep blanks as empty CSV cells so the SQL staging table can detect NULLs.
    frame.to_csv(output_path, index=False, na_rep="")
    return frame


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--seed", type=int, default=42, help="Random seed for repeatable output.")
    parser.add_argument(
        "--output",
        type=Path,
        default=OUTPUT_FILE,
        help="Output CSV path (defaults to ecommerce_raw_data.csv beside this script).",
    )
    args = parser.parse_args()

    data = generate_dataset(seed=args.seed, output_path=args.output)
    exact_duplicates = int(data.duplicated().sum())
    print(f"Generated {len(data):,} rows at {args.output.resolve()}")
    print(f"Exact duplicate rows: {exact_duplicates:,}")
    print(f"Missing Discount: {int(data['Discount'].isna().sum()):,}")
    print(f"Missing Region: {int(data['Region'].isna().sum()):,}")
    print(f"Unique customers: {data['Customer_ID'].nunique():,}")


if __name__ == "__main__":
    main()
