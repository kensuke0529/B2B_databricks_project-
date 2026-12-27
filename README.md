# B2B Sales Analytics

顧客ごとの商品カテゴリ別契約状況や営業活動を分析するためのdbtプロジェクトです。データモデルの設計は [`docs/data_model.md`](docs/data_model.md) を参照してください。

## 構成

- `b2b_sales/`: dbtプロジェクト。DuckDBをローカル分析先として使います。
- `b2b_sales/models/`: Bronze / Silver / Gold に分けたdbtモデル。
  - `bronze/`: rawテーブルのsource定義。
  - `silver/staging/`: rawデータの型変換・正規化。
  - `silver/dimensions/`, `silver/facts/`: 分析用のディメンションとファクト。
  - `silver/quality/`: マスタ不整合などの隔離モデル。
  - `gold/marts/`: 業務分析向けの集計モデル。
- `b2b_sales/seeds/`: Bronzeレイヤーに読み込む小規模なCSVフィクスチャ。
- `b2b_sales/profiles.yml`: このリポジトリ用のDuckDB接続設定。認証情報は含みません。
- `docs/data_model.md`: Fact / Dimension / Mart の設計資料。
- `src/mm_project/generate_mock_data.py`: 大規模モックデータとDuckDB Bronzeテーブルの生成。
- `pyproject.toml`, `uv.lock`: Python依存関係と固定バージョン。

`.venv/`、dbtの`target/`・`logs/`、DuckDBファイルはローカル生成物で、Gitには含めません。

## セットアップ

Python 3.12以上と[uv](https://docs.astral.sh/uv/)を用意し、リポジトリのルートで実行します。

```bash
uv sync
```

dbtコマンドはdbtプロジェクトのディレクトリで実行します。

## データ入力の使い分け

入力データは、目的に応じて次のどちらか一方を選びます。両方とも同じ `bronze` スキーマの `raw_*` テーブルに書き込むため、データは追加・結合されません。後から実行した方法がBronzeの内容を置き換えます。

### 小規模フィクスチャ（動作確認・テスト向け）

`b2b_sales/seeds/` にある少量の固定CSVを使います。数秒でdbtの一連の処理を確認できます。

```bash
cd b2b_sales
uv run dbt seed --full-refresh --profiles-dir .
uv run dbt run --profiles-dir .
uv run dbt test --profiles-dir .
```

### 大規模生成データ（分析・デモ向け）

顧客300社などを含む合成データを生成し、`data/raw/` にCSVを保存したうえで `b2b_sales/dev.duckdb` のBronzeテーブルにロードします。生成CSVはGit管理対象外です。

```bash
# リポジトリのルートで実行
uv run python -m mm_project.generate_mock_data

cd b2b_sales
uv run dbt run --profiles-dir .
uv run dbt test --profiles-dir .
```

生成データを使うときは、その後に `dbt seed` を実行しないでください。Bronzeテーブルが小規模フィクスチャに置き換わります。フィクスチャに戻す場合は、上のフィクスチャ用 `dbt seed --full-refresh` を実行します。

DuckDBの`dev.duckdb`は`b2b_sales/`に作成されます。モデルはBronze / Silver / Goldの各スキーマに出力されます。dbtのカスタムスキーマ名をそのままDuckDBスキーマ名に使うため、`b2b_sales/macros/generate_schema_name.sql`で既定のスキーマ名生成を上書きしています。
