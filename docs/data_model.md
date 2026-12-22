# データモデル設計書

## 1. 設計方針（意思決定記録 / ADR）
- **目的**：既存顧客のクロスセル推進（未契約・未提案カテゴリの特定）と、営業施策・アプローチ別の効果測定。
- **設計ルール**：
  - 進行中・失注データは `fact_sales` に入れず、`fact_sales_activities` で管理する。
  - キャンセルは`amount` をマイナス値で記録する。
  - 履歴管理（SCD Type 2）を行うマスタはサロゲートキー（`*_sk`）を発行し、売上発生日・活動日時点の属性を紐づける。
  - 表記のゆれを掃除して、同じ会社だと見抜き、1つの『統一顧客ID』に貼り直す作業が必要

---

## 2. ER図

```mermaid
erDiagram
    dim_customer ||--o{ fact_sales : "customer_sk"
    dim_product ||--o{ fact_sales : "product_sk"
    dim_staff ||--o{ fact_sales : "staff_sk"

    dim_customer ||--o{ fact_sales_activities : "customer_sk"
    dim_staff ||--o{ fact_sales_activities : "staff_sk"

    dim_customer ||--o{ mart_customer_whitespace : "customer_id"

    fact_sales {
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

    fact_sales_activities {
        string activity_id PK "活動ID"
        string customer_sk FK "顧客履歴キー"
        string staff_sk FK "担当履歴キー"
        string target_category "対象カテゴリ or GENERAL"
        string event_type "訪問/Web商談/展示会/ウェビナー"
        date activity_date "活動日"
        string branch "実施支部"
        string outcome "進行中/成約/失注/参加のみ"
        string linked_order_id "成約時のみ受注ID(NULL許容)"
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

    mart_customer_whitespace {
        string customer_id PK "顧客ID"
        string category PK "商品カテゴリ"
        boolean is_active_contract "過去3年以内に純売上>0か"
        decimal net_sales_3y "直近3年純売上"
        decimal avg_unit_price "平均単価"
        int proposal_count "提案回数"
        int lost_count "失注回数"
        string category_events "カテゴリ別関与イベント順"
        string general_events "顧客全般イベント順(GENERAL)"
        string current_branch "現在担当支部"
    }
```

## 3. テーブル定義・業務ルール

| 種別 | テーブル名 | 1行の粒度（Grain） | 主キー（PK） | 備考・業務ルール |
| --- | --- | --- | --- | --- |
| Fact | `fact_sales` | 確定した1受注明細（キャンセル含む） | `sales_id` | 進行中案件は含めない。`unit_price` を保持。 |
| Fact | `fact_sales_activities` | 1営業アプローチ／イベント参加 | `activity_id` | 特定商材向け以外は `target_category = 'general'`。 |
| Dim | `dim_customer` | 顧客マスタの履歴 | `customer_sk` | 業種・規模の変更履歴を保持 |
| Dim | `dim_product` | 商品マスタの履歴 | `product_sk` | 定価改定・カテゴリ変更履歴を保持 |
| Dim | `dim_staff` | 営業担当の履歴 | `staff_sk` | 異動による部門・支部変更履歴を保持 |
| Mart | `mart_customer_whitespace` | 1顧客 × 1商品カテゴリ | `customer_id`, `category` | 過去3年以内の売上 > 0 をアクティブと判定。 |