# B2B Sales Analytics

顧客ごとの商品カテゴリ別契約状況や営業活動を分析するためのdbtプロジェクトです。データモデルの設計は [`docs/data_model.md`](docs/data_model.md) を参照してください。

## 構成

- `b2b_sales/`: dbtプロジェクト。DuckDBをローカル分析先として使います。
- `b2b_sales/models/`: dbtモデルの配置先。現時点ではSQLモデルは未作成です。
- `b2b_sales/profiles.yml`: このリポジトリ用のDuckDB接続設定。認証情報は含みません。
- `docs/data_model.md`: Fact / Dimension / Mart の設計資料。
- `src/mm_project/`: Pythonパッケージの初期ひな形。
- `pyproject.toml`, `uv.lock`: Python依存関係と固定バージョン。

`.venv/`、dbtの`target/`・`logs/`、DuckDBファイルはローカル生成物で、Gitには含めません。

## セットアップ

Python 3.12以上と[uv](https://docs.astral.sh/uv/)を用意し、リポジトリのルートで実行します。

```bash
uv sync
uv run dbt debug --project-dir b2b_sales --profiles-dir b2b_sales
```

dbtコマンドはリポジトリのルートから実行してください。接続設定のDuckDBパスは、この作業ディレクトリを基準に`b2b_sales/`配下を指します。

## dbtコマンド

```bash
uv run dbt run --project-dir b2b_sales --profiles-dir b2b_sales
uv run dbt test --project-dir b2b_sales --profiles-dir b2b_sales
```