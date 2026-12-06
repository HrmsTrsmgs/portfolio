# Portfolio

ブラウザーで試せる作品と、その仕様・設計を紹介する静的なポータルサイトです。

現在はKizamuの4つの公開構成への入口を用意しています。仕様書へのリンクとAzureへの自動配置は準備中です。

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

ホスト先はAzure Static Web AppsのFreeプランを予定しています。
