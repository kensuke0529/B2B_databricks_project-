このディレクトリはB2B Sales Analyticsのdbtプロジェクトです。プロジェクト全体の構成とセットアップ手順は[リポジトリのREADME](../README.md)を参照してください。

モデルは `models/bronze` のsource定義から始まり、`models/silver` で整形・統合し、`models/gold/marts` で分析用データを作ります。

Bronzeへの入力は、小規模フィクスチャ（`dbt seed`）か大規模生成データ（リポジトリルートで `uv run python -m mm_project.generate_mock_data`）のどちらか一方を選びます。どちらも同じテーブルを置き換えるため、詳しい切り替え手順は[リポジトリのREADME](../README.md#データ入力の使い分け)を参照してください。

入力データを用意した後、dbtコマンドはこのディレクトリで実行します。

```bash
uv run dbt run --profiles-dir .
uv run dbt test --profiles-dir .
```
