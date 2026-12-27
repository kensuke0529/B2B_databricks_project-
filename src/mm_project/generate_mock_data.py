import csv
import random
from datetime import date, timedelta
from pathlib import Path

import duckdb

BASE_DATE = date(2026, 12, 25)
REPO_ROOT = Path(__file__).resolve().parents[2]
RAW_DIR = REPO_ROOT / "data" / "raw"
DB_PATH = REPO_ROOT / "b2b_sales" / "dev.duckdb"

CATEGORIES = ["複合機・PC", "保守サポート", "セキュリティ", "オフィス通販"]
BRANCHES = [
    ("東京", "関東"),
    ("大阪", "関西"),
    ("名古屋", "中部"),
    ("福岡", "九州"),
]
INDUSTRIES = ["製造", "情報通信", "卸売・小売", "建設", "医療・福祉", "サービス"]
COMPANY_SIZES = ["中小", "中堅", "大手"]


def generate_customers(rng: random.Random, n_customers: int = 300) -> list[dict]:
    prefixes = ["株式会社", "(株)", "株式会社 "]
    names = ["青葉", "さくら", "富士", "大和", "星野", "未来", "東洋", "新日本", "太陽", "北斗"]
    suffixes = ["商事", "製作所", "システムズ", "工業", "物産", "テック", "サービス", "企画"]

    rows = []
    for i in range(1, n_customers + 1):
        prefix = rng.choice(prefixes)
        core = f"{rng.choice(names)}{rng.choice(suffixes)}{i:03d}"
        # 表記揺れ（Silver層のクレンジング練習用）
        raw_name = f" {prefix}{core} " if i % 7 == 0 else f"{prefix}{core}"
        valid_from = date(2020, 1, 1) + timedelta(days=rng.randint(0, 700))
        rows.append(
            {
                "customer_id": f"C{i:04d}",
                "customer_name": raw_name,
                "industry": rng.choice(INDUSTRIES),
                "company_size": rng.choice(COMPANY_SIZES),
                "valid_from": valid_from.isoformat(),
                "valid_to": "",
                "is_current": True,
            }
        )
    return rows


def generate_products() -> list[dict]:
    catalog = [
        ("P001", "複合機 A3カラー", "複合機・PC", "複合機", 800000),
        ("P002", "法人ノートPC 14型", "複合機・PC", "PC", 140000),
        ("P003", "デスクトップPC Pro", "複合機・PC", "PC", 120000),
        ("P004", "オンサイト保守パック", "保守サポート", "機器保守", 60000),
        ("P005", "ヘルプデスク年額支援", "保守サポート", "運用支援", 180000),
        ("P006", "UTM統合セキュリティ", "セキュリティ", "ネットワーク", 250000),
        ("P007", "EDRエンドポイント防御", "セキュリティ", "端末対策", 90000),
        ("P008", "クラウドバックアップ", "セキュリティ", "BCP", 110000),
        ("P009", "コピー用紙・トナー定期便", "オフィス通販", "消耗品", 15000),
        ("P010", "オフィス家具セット", "オフィス通販", "什器", 220000),
    ]
    return [
        {
            "product_id": pid,
            "product_name": name,
            "category": cat,
            "subcategory": subcat,
            "list_price": price,
            "valid_from": "2020-01-01",
            "valid_to": "",
            "is_current": True,
        }
        for pid, name, cat, subcat, price in catalog
    ]


def generate_staff(rng: random.Random) -> list[dict]:
    last_names = ["佐藤", "鈴木", "高橋", "田中", "伊藤", "渡辺", "山本", "中村", "小林", "加藤", "吉田", "山田"]
    rows = []
    for i in range(1, 13):
        staff_id = f"S{i:03d}"
        name = f"{last_names[i - 1]} 太郎"
        branch, region = BRANCHES[(i - 1) % len(BRANCHES)]

        # 一部スタッフに異動履歴（SCD Type 2検証用）を入れる
        if i <= 3:
            transfer_date = date(2025, 10, 1)
            new_branch, new_region = BRANCHES[i % len(BRANCHES)]
            rows.append(
                {
                    "staff_id": staff_id,
                    "staff_name": name,
                    "department": f"法人営業{(i % 3) + 1}部",
                    "branch": branch,
                    "region": region,
                    "valid_from": "2020-04-01",
                    "valid_to": transfer_date.isoformat(),
                    "is_current": False,
                }
            )
            rows.append(
                {
                    "staff_id": staff_id,
                    "staff_name": name,
                    "department": f"法人営業{((i + 1) % 3) + 1}部",
                    "branch": new_branch,
                    "region": new_region,
                    "valid_from": transfer_date.isoformat(),
                    "valid_to": "",
                    "is_current": True,
                }
            )
        else:
            rows.append(
                {
                    "staff_id": staff_id,
                    "staff_name": name,
                    "department": f"法人営業{(i % 3) + 1}部",
                    "branch": branch,
                    "region": region,
                    "valid_from": "2021-04-01",
                    "valid_to": "",
                    "is_current": True,
                }
            )
    return rows


def generate_sales(
    rng: random.Random,
    customers: list[dict],
    products: list[dict],
) -> tuple[list[dict], dict[str, list[str]]]:
    prod_by_cat: dict[str, list[dict]] = {c: [] for c in CATEGORIES}
    for p in products:
        prod_by_cat[p["category"]].append(p)

    # 意図的に「単一商材のみの顧客」を約半数作る（ホワイトスペース分析を映えさせるため）
    cust_categories: dict[str, list[str]] = {}
    for c in customers:
        n_cats = rng.choices([0, 1, 2, 3], weights=[0.1, 0.5, 0.3, 0.1])[0]
        cust_categories[c["customer_id"]] = rng.sample(CATEGORIES, k=n_cats)

    rows = []
    sales_idx = 1
    start_date = BASE_DATE - timedelta(days=365 * 4)

    for c in customers:
        cid = c["customer_id"]
        owned_cats = cust_categories[cid]
        if not owned_cats:
            continue

        staff_id = f"S{rng.randint(1, 12):03d}"
        n_orders = rng.randint(2, 16)
        for _ in range(n_orders):
            cat = rng.choice(owned_cats)
            prod = rng.choice(prod_by_cat[cat])
            order_date = start_date + timedelta(days=rng.randint(0, 365 * 4))
            unit_price = prod["list_price"]
            qty = rng.randint(1, 5)
            discount = rng.choice([0, 0, 0, 5000, 10000])
            amount = max(0, unit_price * qty - discount)
            ord_id = f"ORD{sales_idx:06d}"

            rows.append(
                {
                    "sales_id": f"SL{sales_idx:06d}",
                    "order_id": ord_id,
                    "original_order_id": "",
                    "customer_id": cid,
                    "product_id": prod["product_id"],
                    "staff_id": staff_id,
                    "order_date": order_date.isoformat(),
                    "unit_price": unit_price,
                    "quantity": qty,
                    "discount": discount,
                    "amount": amount,
                }
            )
            sales_idx += 1

            # 約4%の確率で赤伝（一部または全量キャンセル）を生成
            if rng.random() < 0.04 and order_date < BASE_DATE - timedelta(days=10):
                cancel_qty = rng.randint(1, qty)
                cancel_date = order_date + timedelta(days=rng.randint(1, 10))
                rows.append(
                    {
                        "sales_id": f"SL{sales_idx:06d}",
                        "order_id": f"RED{sales_idx:06d}",
                        "original_order_id": ord_id,
                        "customer_id": cid,
                        "product_id": prod["product_id"],
                        "staff_id": staff_id,
                        "order_date": cancel_date.isoformat(),
                        "unit_price": unit_price,
                        "quantity": -cancel_qty,
                        "discount": 0,
                        "amount": -(unit_price * cancel_qty),
                    }
                )
                sales_idx += 1

    # Quarantine検証用にマスタ未登録の明細を5件混入させる
    for k in range(5):
        rows.append(
            {
                "sales_id": f"SL{sales_idx:06d}",
                "order_id": f"ORD_ERR_{k + 1}",
                "original_order_id": "",
                "customer_id": f"X99{k}",
                "product_id": "P001",
                "staff_id": "S001",
                "order_date": (BASE_DATE - timedelta(days=rng.randint(1, 30))).isoformat(),
                "unit_price": 100000,
                "quantity": 1,
                "discount": 0,
                "amount": 100000,
            }
        )
        sales_idx += 1

    return rows, cust_categories


def generate_activities(
    rng: random.Random,
    customers: list[dict],
    sales_rows: list[dict],
) -> list[dict]:
    won_orders_by_cust: dict[str, list[dict]] = {}
    for s in sales_rows:
        if s["quantity"] > 0 and s["customer_id"].startswith("C"):
            won_orders_by_cust.setdefault(s["customer_id"], []).append(s)

    memos = {
        "WON": [
            "既存機器の更新タイミングで追加提案を実施。コストメリットに納得いただき成約。",
            "情報システム担当者よりセキュリティ強化の要望があり、稟議通過後に受注。",
        ],
        "LOST": [
            "他社製品の価格と比較され今回は見送り。次回更新半年前に再アプローチ予定。",
            "予算確保が来期以降になるとのことで一旦失注。関係維持は継続。",
        ],
        "IN_PROGRESS": [
            "セキュリティ診断の簡易レポートを提示。来週の役員会で検討予定。",
            "保守コスト削減案を見積提示中。現場担当者は前向きだが決裁者確認待ち。",
        ],
        "ATTENDED": [
            "DX・セキュリティ最新動向ウェビナーに参加。アンケートで導入検討ありと回答。",
            "年次展示会ブースへ来場。カタログを持ち帰り、後日フォロー架電予定。",
        ],
    }

    rows = []
    act_idx = 1
    start_date = BASE_DATE - timedelta(days=365 * 2)

    for c in customers:
        cid = c["customer_id"]
        staff_id = f"S{rng.randint(1, 12):03d}"
        n_acts = rng.randint(0, 7)

        for _ in range(n_acts):
            act_date = start_date + timedelta(days=rng.randint(0, 365 * 2))
            is_event = rng.random() < 0.35
            if is_event:
                event_type = "イベント"
                target_cat = rng.choice([*CATEGORIES, "GENERAL", "GENERAL"])
                outcome = "ATTENDED"
                linked = ""
            else:
                event_type = "個別提案"
                target_cat = rng.choice(CATEGORIES)
                outcome = rng.choices(["WON", "LOST", "IN_PROGRESS"], weights=[0.25, 0.45, 0.30])[0]
                linked = ""
                if outcome == "WON" and cid in won_orders_by_cust:
                    linked = rng.choice(won_orders_by_cust[cid])["order_id"]

            rows.append(
                {
                    "activity_id": f"ACT{act_idx:06d}",
                    "customer_id": cid,
                    "staff_id": staff_id,
                    "target_category": target_cat,
                    "event_type": event_type,
                    "activity_date": act_date.isoformat(),
                    "outcome": outcome,
                    "linked_order_id": linked,
                    "memo_text": rng.choice(memos[outcome]),
                }
            )
            act_idx += 1
    return rows


def generate_support_tickets(rng: random.Random, customers: list[dict]) -> list[dict]:
    complaint_open_texts = [
        "【要対応】複合機の紙詰まりが先週から3回連続で発生。保守担当の折り返しが遅いと強いお叱り。",
        "請求金額が契約内容と異なるとの指摘あり。現在経理と確認中だが顧客側が保留・不信感。",
        "設定変更後のネットワーク遅延についてクレーム。営業からの謝罪と現地調査を待っている状態。",
    ]
    complaint_closed_texts = [
        "納期遅延についてご指摘をいただいたが、代替機手配と謝罪訪問で納得いただきクローズ。",
        "請求書記載ミスを修正・再発行し、先方担当者より了承済み。",
    ]
    inquiry_texts = [
        "契約更新時期とライセンス追加手順についての一般的な問い合わせ。案内メール送付済み。",
        "トナー回収依頼および消耗品発注サイトへのログイン方法確認。",
    ]

    rows = []
    t_idx = 1
    for c in customers:
        cid = c["customer_id"]
        # 約10%の顧客に「未解決クレーム（決定論ブロック対象）」を持たせる
        if rng.random() < 0.10:
            rows.append(
                {
                    "ticket_id": f"TKT{t_idx:06d}",
                    "customer_id": cid,
                    "created_at": (BASE_DATE - timedelta(days=rng.randint(1, 20))).isoformat(),
                    "category": "クレーム",
                    "ticket_status": "OPEN",
                    "summary_text": rng.choice(complaint_open_texts),
                }
            )
            t_idx += 1

        # 通常の問い合わせや解決済みクレーム
        for _ in range(rng.randint(0, 2)):
            is_closed_complaint = rng.random() < 0.2
            rows.append(
                {
                    "ticket_id": f"TKT{t_idx:06d}",
                    "customer_id": cid,
                    "created_at": (BASE_DATE - timedelta(days=rng.randint(10, 365))).isoformat(),
                    "category": "クレーム" if is_closed_complaint else rng.choice(["問い合わせ", "障害"]),
                    "ticket_status": "CLOSED",
                    "summary_text": rng.choice(
                        complaint_closed_texts if is_closed_complaint else inquiry_texts
                    ),
                }
            )
            t_idx += 1
    return rows


def write_csv(path: Path, rows: list[dict]) -> None:
    if not rows:
        return
    with path.open("w", encoding="utf-8", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
        writer.writeheader()
        writer.writerows(rows)


def load_to_duckdb() -> None:
    DB_PATH.parent.mkdir(parents=True, exist_ok=True)
    con = duckdb.connect(str(DB_PATH))
    con.execute("CREATE SCHEMA IF NOT EXISTS bronze;")

    table_specs = {
        "raw_customers": {"valid_from": "DATE", "valid_to": "DATE", "is_current": "BOOLEAN"},
        "raw_products": {
            "list_price": "DECIMAL(18,2)",
            "valid_from": "DATE",
            "valid_to": "DATE",
            "is_current": "BOOLEAN",
        },
        "raw_staff": {"valid_from": "DATE", "valid_to": "DATE", "is_current": "BOOLEAN"},
        "raw_sales": {
            "original_order_id": "VARCHAR",
            "order_date": "DATE",
            "unit_price": "DECIMAL(18,2)",
            "quantity": "INTEGER",
            "discount": "DECIMAL(18,2)",
            "amount": "DECIMAL(18,2)",
        },
        "raw_sales_activities": {"activity_date": "DATE", "linked_order_id": "VARCHAR"},
        "raw_support_tickets": {"created_at": "DATE"},
    }

    for table_name, types_map in table_specs.items():
        csv_path = (RAW_DIR / f"{table_name}.csv").as_posix()
        types_sql = ", ".join(f"'{k}': '{v}'" for k, v in types_map.items())
        con.execute(
            f"""
            CREATE OR REPLACE TABLE bronze.{table_name} AS
            SELECT * FROM read_csv(
                '{csv_path}',
                header = true,
                nullstr = '',
                types = {{{types_sql}}}
            );
            """
        )
        cnt = con.execute(f"SELECT COUNT(*) FROM bronze.{table_name}").fetchone()[0]
        print(f"Loaded bronze.{table_name}: {cnt} rows")

    con.close()


def main() -> None:
    rng = random.Random(42)
    RAW_DIR.mkdir(parents=True, exist_ok=True)

    customers = generate_customers(rng, n_customers=300)
    products = generate_products()
    staff = generate_staff(rng)
    sales, _ = generate_sales(rng, customers, products)
    activities = generate_activities(rng, customers, sales)
    tickets = generate_support_tickets(rng, customers)

    write_csv(RAW_DIR / "raw_customers.csv", customers)
    write_csv(RAW_DIR / "raw_products.csv", products)
    write_csv(RAW_DIR / "raw_staff.csv", staff)
    write_csv(RAW_DIR / "raw_sales.csv", sales)
    write_csv(RAW_DIR / "raw_sales_activities.csv", activities)
    write_csv(RAW_DIR / "raw_support_tickets.csv", tickets)

    load_to_duckdb()


if __name__ == "__main__":
    main()