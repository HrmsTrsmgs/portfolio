# Portfolio

ブラウザーで試せる作品と、その仕様・設計を紹介する静的なポータルサイトです。

Kizamuの4つの公開構成と、HTTP API・C#・TypeScriptの仕様書を案内します。 SpreadsheetAsData、DocumentAsData、KotowariのAPI仕様書も参照できます。

## 手元で見る

`site/index.html` をブラウザーで開きます。ポータルの表示自体にNode.jsや.NETは必要ありません。


Azure Static Web Appsのローカルプレビューを使う場合は、Node.jsとnpmを用意し、リポジトリのルートで実行します。

```powershell
npm ci
npm run preview
```

[ローカルプレビュー](http://localhost:4280/)を開きます。終了するときはターミナルでCtrl+Cを押します。

## 構成

- `site/`: 公開するHTML・CSS。
- 各作品の仕様書: 各作品のリポジトリで生成し、このサイトから案内する方針です。

ポータルとKizamuの仕様書は、それぞれ別のAzure Static Web Apps（Freeプラン）に配置します。Azureへの自動配置は準備中です。

公開する手順は [ポートフォリオ本体の Azure 公開](docs/portfolio-release.md) と [Kizamu の Azure リリース](docs/kizamu-release.md) を参照してください。
