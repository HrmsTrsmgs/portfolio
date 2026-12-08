# ポートフォリオ本体の Azure 公開

[Publish portfolio](../.github/workflows/publish-portfolio.yml) は、`main` でポートフォリオに関わるファイルが更新されたとき、`site/` を既存の Azure Static Web App に配置します。配置後、公開サイトのトップページと CSS が、配置したファイルと一致することを確認します。

## 初回設定

既存の公開ポータルを引き継ぐ場合は、公開中の Kizamu 仕様書リンクを含む `site/index.html` が `main` に入っていることを初回実行前に確認します。

1. `portfolio` の GitHub リポジトリで **Settings → Environments** を開き、`azure-portfolio` 環境を用意します。デプロイ可能なブランチは `main` にします。
2. Azure で `portfolio` の `azure-portfolio` 環境を信頼する OIDC のフェデレーションを設定します。実行時の ID はポートフォリオ用 Static Web App の参照と配置トークンの取得が必要です。新設リポジトリの OIDC subject には所有者とリポジトリの不変 ID を含めます。[Azure Login での OIDC 認証](https://learn.microsoft.com/azure/developer/github/connect-from-azure-openid-connect) ・ [不変 ID を使う OIDC subject](https://learn.microsoft.com/entra/workload-id/workload-identities-github-immutable-subjects)
3. GitHub の `azure-portfolio` 環境に次の変数を登録します。

| GitHub 環境変数 | 設定する値 |
| --- | --- |
| `AZURE_CLIENT_ID` | フェデレーションを設定した Azure ID のクライアント ID |
| `AZURE_TENANT_ID` | Microsoft Entra テナント ID |
| `AZURE_SUBSCRIPTION_ID` | 配置先の Azure サブスクリプション ID |
| `PORTFOLIO_SITE_ID` | ポートフォリオ本体の Static Web App リソース ID |

## 手動公開

**Actions → Publish portfolio → Run workflow** で `main` を選びます。GitHub CLI からも開始できます。

```powershell
gh workflow run publish-portfolio.yml --ref main
```
