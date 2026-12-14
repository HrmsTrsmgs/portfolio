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
- `portfolio` はポータル本体を公開し、作品紹介と各公開先へのリンクを管理します。
- Kizamu のアプリ・API・仕様書は Kizamu 側の CI/CD で公開します。各ライブラリの仕様書はそれぞれのリポジトリで公開します。

公開手順は [ポートフォリオ本体の Azure 公開](docs/portfolio-release.md) を参照してください。
