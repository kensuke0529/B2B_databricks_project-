# B2B Sales Analytics & Cross-Sell Platform

架空の複合BtoB IT商社（ハードウェア・保守・SaaS・関連商材を扱うモデル）を想定し、**営業担当が1日の始まりに訪問予定企業のクロスセル機会と注意点を確認できる**データ基盤プロジェクトです。

> **Current Status**: `WIP（Mart層まで構築済み／BI・Genie検証中）`

---

## 1. Business Problem & Target Users

### Target User & Use Case
* **最初の利用者**: 現場の営業担当
* **利用シーン**: 1日の始まりに、その日訪問予定の企業ごとに以下をすぐ確認し、提案方針を決める。
  * これまでの購入商品・契約状況
  * 最近のイベント参加履歴・3年間の売上推移
  * クレームの有無（**未解決クレームがある場合は売り込みを停止し、対応と継続防衛を優先する**）
  * 次に提案すべきクロスセル候補商品

### KPIs（追う成果指標）
* **Primary KPI**:
  * クロスセル率
  * 既存顧客の売上上昇率
* **Guardrail（守る指標）**:
  * 顧客継続率（未解決クレーム顧客への不適切な営業を防止）

### Cross-Sell Recommendation Logic（仮説）
* **V1（現行・説明可能なルールベース）**:
  * イベントに積極的に参加しているにもかかわらず、関連商品を未購入の企業を候補化
  * 同業種・同規模企業の購入パターンと比較し、未導入カテゴリを抽出
  * 未解決クレームありの企業はクロスセル対象から除外し、優先対応フラグを付与
  * 購入実績は基準日から直近3年間で判定し、比較対象は同業種・同規模の顧客とする。
  * イベントは直近1年間の `ATTENDED` のみを対象にし、対象カテゴリが `GENERAL` の活動は推奨判定から除外する。
  * 比較対象が5社未満の場合、同業導入率は `NULL` とする。
  * スコアはイベント参加ありで1.0点、同業導入率×0.5点。購入済みまたは未解決クレームありの場合は0点とし、正のスコアのみ順位付けする。
* **V2（将来拡張）**:
  * 実績データが蓄積した段階で、クロスセル成約率の予測モデル化を検討

---

## 2. Current Status（できること／まだできていないこと）

### Implemented（動作確認済み）
* Pythonによるモックデータ生成（CSV）
* ローカル環境（DuckDB）および `dbt-databricks` を用いたデータモデリング（Mart層まで）
* `mart_account_subcategory`（縦持ち）: 現行顧客 × 現行カテゴリ × サブカテゴリで1行。購入実績・カテゴリイベント・同業導入率・クロスセルスコアと順位を保持し、未購入の組み合わせも残す。
* `mart_account_rec`（横持ち）: 現行顧客1社で1行。顧客・クレーム情報、大カテゴリ購入フラグ4列、推奨Top 1を保持。

### In Progress / Not Yet Implemented（現状の課題）
* **BI / Genie**: Databricks AI/BI Dashboard および Genie での確認・精度検証が未完了
* **データ投入の再現性**: 手動CSV前提のため、日次バッチ／S3連携／増分取り込み（Auto Loader等）は未実装
* **テスト・CI/CD**: データ品質テストの精細化、GitHub Actions等の自動チェックは未整備
* **非構造化データ・AI活用**: 商談メモ・提案PDF等を用いたLLM活用は未着手

---

## 3. Architecture

※実線＝構築済み／点線＝今後の計画

```mermaid
flowchart LR
    subgraph Now["Current (Implemented)"]
        PY["Python Mock CSV"] --> DBT["dbt (DuckDB / dbt-databricks)"]
        DBT --> MART["Databricks Gold / Mart"]
    end

    subgraph Next["Planned"]
        S3["AWS S3 / Batch Landing"] -.-> AL["Auto Loader (availableNow)"]
        AL -.-> DBT
        MART -.-> BI["AI/BI Dashboard & Genie"]
        DOCS["商談メモ / PDF"] -.-> AI["RAG / AI Agent (MLflow Eval)"]
        MART -.-> AI
    end
```

主要な処理は `src/mm_project/generate_mock_data.py` でモックCSVを生成してDuckDBのBronzeにロードし、`b2b_sales/models/` のBronze source → Silver staging / dimensions / facts → Gold martsの順にdbtで変換します。

---

## 4. Tech Stack & Design Trade-offs

### Why `DuckDB + dbt + Databricks`?
* **ビジネス要件に基づく鮮度選択**: 利用シーンが「1日の始まり」のため、**日次バッチ（深夜〜早朝更新）で十分**であり、常時起動のリアルタイムストリーミングは現段階では採用しない。
* **可搬性とコスト効率**: ローカル（DuckDB + GitHub）で低コストかつ高速に開発・検証し、同じdbtモデルをクラウド（Databricks）へ載せてスケールさせる構成。
* **管理性と拡張性**: Databricks Jobs単体でSQLを並べるよりも、dbtのDAG管理・データテストにより変更時の影響を追いやすい。また将来的な商談メモ・PDF等のAI活用まで同一プラットフォーム（Databricks）上でつなげやすい。

### Accepted Trade-offs（引き受けているデメリット）
1. **初期規模に対するオーバースペック**: 現在のモックデータ量に対しては過剰設計だが、将来の大規模データ・非構造化AI連携を見据えた先行投資として採用。
2. **管理ツール・CI/CD負荷の増加**: DuckDB / dbt / Databricks / GitHub Actions の境界管理と保守コストが発生する。
   * SQL方言差はdbtのadapter dispatch macroに閉じ込め、モデル本体は両adapterで使えるSQLを基本とする。ローカルDuckDBでテスト後、Databricksでもビルドを確認する。Bronzeデータの投入経路は実行環境ごとに分け、Databricks実行前に同環境のBronzeテーブルを用意する。
3. **プラットフォーム変化への追随コスト**: Databricksは機能名・API・ランタイムの更新頻度が高いため、継続的なアップデート対応が必要になる。

---

## 5. Roadmap（今後の優先順位）

1. **README整備**（設計前提・現状・トレードオフの明文化）← イマココ
2. **データ品質テストの精細化**（`unique` / `not_null` / JOIN後の件数・金額整合等）
3. **BI・Genieの精度検証**（営業担当の「朝の業務フロー」で使える形に落とし込む）
4. **AWS S3連携・日次バッチ化**（再現可能なデータ生成・Auto Loader増分取込・べき等性検証）
5. **非構造化データ（商談メモ・PDF）を活用したAI/LLM連携**（評価・権限制御込み）

---

## 6. How to Run

### Local (DuckDB)

リポジトリのルートで依存関係を同期し、モックCSV生成とDuckDBのBronzeロードを行います。

```bash
uv sync
uv run python src/mm_project/generate_mock_data.py
```

続けてdbtプロジェクトのディレクトリでモデルとテストを実行します。

```bash
cd b2b_sales
uv run dbt deps --profiles-dir .
uv run dbt build --profiles-dir . --target dev
```

### Databricks (`dbt-databricks`)

`DATABRICKS_HOST`、`DATABRICKS_HTTP_PATH`、`DATABRICKS_TOKEN` を環境変数に設定してください。Databricks側へのBronzeデータ取り込みはこのリポジトリでは自動化していないため、実行前に `b2b_project.bronze` の入力テーブルを用意します。

```bash
cd b2b_sales
uv run dbt deps --profiles-dir .
uv run dbt debug --profiles-dir . --target databricks
uv run dbt build --profiles-dir . --target databricks
```
