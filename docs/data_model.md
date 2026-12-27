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
    dim_customer ||--o{ mart_customer_crosssale : "customer_id"
    stg_support_tickets ||--o{ mart_customer_crosssale : "customer_id"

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

    mart_customer_crosssale {
        string customer_id PK "顧客ID"
        string customer_name "顧客名"
        string industry "業種"
        string company_size "従業員規模"
        string category PK "商品カテゴリ"
        boolean is_active_contract "過去3年以内に純売上>0か"
        decimal net_sales_3y "直近3年純売上"
        decimal avg_unit_price "平均単価"
        int proposal_count "提案回数"
        int lost_count "失注回数"
        string category_events "カテゴリ別関与イベント順"
        string category_memos "カテゴリ別商談メモ"
        string general_events "顧客全般イベント順(general)"
        string general_memos "顧客全般商談メモ"
        string current_branch "現在担当支部"
        int open_complaint_count "未解決クレーム数"
        boolean has_open_complaint "未解決クレームあり"
        string open_complaint_summary "最新の未解決クレーム概要"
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
| Mart | `mart_customer_crosssale` | 1顧客 × 1商品カテゴリ | `customer_id`, `category` | 顧客属性・営業メモ・未解決クレーム情報を含む。過去3年以内の純売上 > 0 をアクティブと判定。 |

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
- `mart_customer_crosssale`は**現行顧客 × 現行商品カテゴリ**を全件作り、その後に集計済みの売上・活動をLEFT JOINする。売上や活動がない組み合わせも残るため、未契約・未提案カテゴリを見つけられる。
- 売上の集計では、Factを`customer_sk`・`product_sk`でDimに結び、履歴の正しい顧客・カテゴリを取得してから`customer_id`・`category`でまとめる。Martの粒度と主キーは`customer_id`＋`category`であり、履歴SKをMartの行キーにはしない。
- `stg_products.category`と`stg_sales_activities.target_category`は`UPPER(TRIM(...))`で正規化する。カテゴリ別の売上・活動は正規化済みの`category`同士で結合する。
- `net_sales_3y`は直近3年の`amount`合計（キャンセルはマイナス）。`is_active_contract`は`net_sales_3y > 0`。`avg_unit_price`は数量加重で、`sum(unit_price * quantity) / sum(quantity)`。数量合計が0ならNULL。
- 活動指標は現在、活動日による期間制限をせず全履歴を対象にする。`proposal_count`は`event_type = '個別提案'`、`lost_count`は`outcome = 'LOST'`を数える。カテゴリ別活動は`target_category`で集計し、`GENERAL`活動は顧客単位に集約して各カテゴリ行に付与する。
- `customer_name`・`industry`・`company_size`は現行顧客Dimから取得する。`category_memos`と`general_memos`は活動Factの商談メモを時系列に集約する。
- `open_complaint_count`は`category = 'クレーム'`かつ`ticket_status = 'OPEN'`のチケット数。`has_open_complaint`が真なら、下流の決定論ゲートで提案価格をブロックできる。`open_complaint_summary`は作成日時が最新の未解決クレーム概要。Mart自体は価格を計算しない。
- `current_branch`は顧客に対する担当者割当データがないため、最新活動の担当者の現行`dim_staff.branch`を代替値としている。担当者割当を正確に出すには、顧客と担当者の現行関係を別途管理する必要がある。