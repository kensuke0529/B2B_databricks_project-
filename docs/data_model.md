# データモデル設計書

## 1. 設計方針
- **目的**：既存顧客のクロスセル推進（未契約・未提案カテゴリの特定）と、営業施策・アプローチ別の効果測定。
- **設計ルール**：
  - 進行中・失注データは `fct_sales` に入れず、`fct_sales_activities` で管理する。
  - キャンセルは`amount` をマイナス値で記録する。
  - 履歴管理（SCD Type 2）を行うマスタはサロゲートキー（`*_sk`）を発行し、売上発生日・活動日時点の属性を紐づける。
  - 表記のゆれを掃除して、同じ会社だと見抜き、1つの『統一顧客ID』に貼り直す作業が必要

### dbtモデルのレイヤー
- `models/bronze/` は入力元テーブルの定義、`seeds/` は再現可能な小規模CSVフィクスチャ。
- `models/silver/staging/` は型変換・正規化、`dimensions/` と `facts/` は履歴キーを付けた分析用モデル、`quality/` は不整合データの隔離。
- `models/gold/marts/` は利用者向けの集計モデル。各層は同名のDuckDBスキーマに出力する。

---

## 2. ER図

```mermaid
erDiagram
    dim_customer ||--o{ fct_sales : "customer_sk"
    dim_product ||--o{ fct_sales : "product_sk"
    dim_staff ||--o{ fct_sales : "staff_sk"

    dim_customer ||--o{ fct_sales_activities : "customer_sk"
    dim_staff ||--o{ fct_sales_activities : "staff_sk"
    dim_customer ||--o{ mart_account_subcategory : "customer_id"
    dim_customer ||--o| mart_account_rec : "customer_id"
    mart_account_rec ||--|{ mart_account_subcategory : "customer_id"
    stg_support_tickets ||--o{ mart_account_subcategory : "customer_id"

    fct_sales {
        string sales_id PK "明細ID"
        string order_id "受注ID"
        string customer_sk FK "顧客履歴キー"
        string product_sk FK "商品履歴キー"
        string staff_sk FK "担当履歴キー"
        date order_date "受注日"
        decimal unit_price "発生時単価"
        int quantity "数量"
        decimal discount "割引額"
        decimal amount "確定金額(キャンセルはマイナス)"
    }

    fct_sales_activities {
        string activity_id PK "活動ID"
        string customer_sk FK "顧客履歴キー"
        string staff_sk FK "担当履歴キー"
        string customer_id "顧客ID"
        string staff_id "担当者ID"
        string target_category "対象カテゴリ or GENERAL"
        string event_type "訪問/Web商談/展示会/ウェビナー"
        date activity_date "活動日"
        string branch "実施支部"
        string outcome "進行中/成約/失注/参加のみ"
        string linked_order_id "成約時のみ受注ID(NULL許容)"
        string memo_text "商談メモ"
    }

    stg_support_tickets {
        string ticket_id PK "チケットID"
        string customer_id FK "顧客ID"
        date created_at "受付日"
        string category "問い合わせ/障害/クレーム"
        string ticket_status "OPEN/CLOSED"
        string summary_text "チケット概要"
    }

    dim_customer {
        string customer_sk PK "顧客履歴キー"
        string customer_id "顧客ID"
        string customer_name "顧客名"
        string industry "業種"
        string company_size "従業員規模"
        date valid_from "有効開始日"
        date valid_to "有効終了日"
        boolean is_current "最新フラグ"
    }

    dim_product {
        string product_sk PK "商品履歴キー"
        string product_id "商品ID"
        string product_name "商品名"
        string category "カテゴリ(複合機/SaaS/保守等)"
        string subcategory "サブカテゴリ"
        decimal list_price "標準定価"
        date valid_from "有効開始日"
        date valid_to "有効終了日"
        boolean is_current "最新フラグ"
    }

    dim_staff {
        string staff_sk PK "担当履歴キー"
        string staff_id "社員ID"
        string staff_name "氏名"
        string department "部門"
        string branch "支部"
        string region "地域"
        date valid_from "有効開始日"
        date valid_to "有効終了日"
        boolean is_current "最新フラグ"
    }

    mart_account_subcategory {
        string customer_id PK "顧客ID"
        string customer_name "顧客名"
        string industry "業種"
        string company_size "従業員規模"
        string category PK "商品カテゴリ"
        string subcategory PK "商品サブカテゴリ"
        boolean is_purchased_3y "基準日から直近3年に純売上>0か"
        decimal net_sales_3y "直近3年純売上"
        decimal avg_unit_price "平均単価"
        int proposal_count "提案回数"
        int lost_count "失注回数"
        string category_activities "カテゴリ別営業活動"
        string general_activities "顧客全般イベント・活動"
        boolean has_recent_event "直近1年の対象カテゴリイベント参加"
        int peer_count "自社を除く同業・同規模顧客数"
        decimal peer_adoption_rate "peer_count 5以上で算出"
        decimal cross_sell_score "V1ルールベーススコア"
        string recommendation_reason "推奨根拠"
        int rec_rank "顧客内の推奨順位"
        string current_branch "現在担当支部"
        int open_complaint_count "未解決クレーム数"
        boolean has_open_complaint "未解決クレームあり"
        string open_complaint_summary "最新の未解決クレーム概要"
    }

    mart_account_rec {
        string customer_id PK "顧客ID・1顧客1行"
        string customer_name "顧客名"
        string industry "業種"
        string company_size "従業員規模"
        string current_branch "現在担当支部"
        boolean has_open_complaint "未解決クレームあり"
        int open_complaint_count "未解決クレーム数"
        string open_complaint_summary "最新の未解決クレーム概要"
        boolean has_mfp_pc "複合機・PCのいずれかを購入"
        boolean has_maintenance_support "保守サポートのいずれかを購入"
        boolean has_security "セキュリティのいずれかを購入"
        boolean has_office_supply "オフィス通販のいずれかを購入"
        string top1_recommended_category "推奨カテゴリ"
        string top1_recommended_subcategory "推奨サブカテゴリ"
        decimal top1_cross_sell_score "推奨スコア"
        string top1_recommendation_reason "推奨根拠"
    }
```

## 3. テーブル定義・業務ルール

| 種別 | テーブル名 | 1行の粒度（Grain） | 主キー（PK） | 備考・業務ルール |
| --- | --- | --- | --- | --- |
| Fact | `fct_sales` | 確定した1受注明細（キャンセル含む） | `sales_id` | 進行中案件は含めない。`unit_price` を保持。 |
| Fact | `fct_sales_activities` | 1営業アプローチ／イベント参加 | `activity_id` | 特定商材向け以外は `target_category = 'GENERAL'`。 |
| Staging | `stg_support_tickets` | 1サポートチケット | `ticket_id` | 未解決クレームの件数・概要を顧客単位に集約する。 |
| Dim | `dim_customer` | 顧客マスタの履歴 | `customer_sk` | 業種・規模の変更履歴を保持 |
| Dim | `dim_product` | 商品マスタの履歴 | `product_sk` | 定価改定・カテゴリ変更履歴を保持 |
| Dim | `dim_staff` | 営業担当の履歴 | `staff_sk` | 異動による部門・支部変更履歴を保持 |
| Mart | `mart_account_subcategory` | 1顧客 × 1商品カテゴリ × 1サブカテゴリ | `customer_id`, `category`, `subcategory` | 現行カタログの全組み合わせを作り、購入・イベント・同業導入率・スコア・順位を保持。 |
| Mart | `mart_account_rec` | 1顧客 | `customer_id` | 営業画面・Genie用。大カテゴリ購入フラグ4列と推奨Top 1を保持。 |

## 4. SK・Dim・Fact・Martの使い分け

### サロゲートキー（SK）
- `customer_sk`、`product_sk`、`staff_sk`は、SCD Type 2で管理する**履歴行ごとのキー**。同じ顧客・商品・担当者でも、属性の有効期間が変われば別のSKになる。
- FactをDimにつなぐときは、Factの日付がDimの有効期間に入る行をSKで参照する。期間条件は `event_date >= valid_from` かつ `valid_to is null or event_date < valid_to`。
- `customer_id`や`product_id`は業務上のID（自然キー）。履歴行を参照するFactのFKにはSKを使い、異なる履歴行を顧客単位にまとめるときは`customer_id`を使う。
- 顧客表記ゆれを統一し、同じ会社に同じ`customer_id`を割り当ててから集計する。名寄せができていないと、同じ会社がMartで別顧客になる。

### DimとFact
- Dimは顧客・商品・担当者の属性と有効期間を持つ。`is_current = true`は現行行、`valid_from` / `valid_to`は履歴の有効期間を表す。
- `fct_sales`の粒度は受注明細1行（キャンセル明細を含む）。`fct_sales_activities`の粒度は営業活動・イベント1件。別々の粒度のFactを明細同士で直接JOINすると行が増えて金額や件数が重複するため、基本は別々に集計する。
- 成約活動と売上を注文単位で結びたい場合は`linked_order_id`を使えるが、受注明細との多対多・1対多を確認し、注文など共通の粒度へ先に集計する。

### Cross-sell Mart
- `mart_account_subcategory`は**現行顧客 × 現行商品カテゴリ × サブカテゴリ**を全件作り、その粒度で直近3年間の購入実績を集計する。購入のない組み合わせも残す。基準日は`var('as_of_date', '2026-12-25')`で指定する。
- 購入判定は`is_purchased_3y`に保持し、契約状態を表す別名へ置き換えない。イベント参加は直近1年間の`イベント`・`ATTENDED`かつ対象カテゴリ一致のみで判定し、`GENERAL`は含めない。
- 比較導入率は対象顧客自身を除く同業種・同規模・同カテゴリ・同サブカテゴリの顧客で算出する。比較対象が5社未満の場合も行を残し、導入率をNULLにする。
- 購入済みまたは未解決クレームありの場合のスコアは0。それ以外はイベント参加にV1仮置きの1.0点、比較対象5社以上の場合に導入率×0.5点を加算する。正のスコアだけ顧客内順位を付け、スコア・導入率・カテゴリ・サブカテゴリの順に決定する。
- `mart_account_rec`は1顧客1行とし、大カテゴリ購入フラグは各カテゴリのサブカテゴリを1つでも購入していればtrue。`rec_rank = 1`の推奨だけを表示し、未解決クレーム顧客には推奨を表示しない。