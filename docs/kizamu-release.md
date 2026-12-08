# Kizamu の Azure リリース

[Release Kizamu](../.github/workflows/release-kizamu.yml) は `portfolio` の `main` で、毎日 **03:17（日本時間）** に Azure Container Registry（ACR）を確認します。更新があれば、6つの Container App と仕様書を配置し、公開先の検証がすべて通った時点でリリースを記録します。公開済みのダイジェストと一致するときは配置を省略します。

## 初回設定

1. Kizamu の CI が、アプリのイメージと仕様書 ZIP を含むリリース用イメージを ACR に発行できることを確認します。切り替え時は、Kizamu 側の旧配置ジョブによる Azure の更新を終了し、実行中や待機中の旧配置ジョブがなくなってから、配置を `portfolio` 側に移します。
2. `portfolio` の GitHub リポジトリで **Settings → Environments** を開き、`azure-demo` 環境を設定します。デプロイ可能なブランチは `main` にします。
3. Azure で `portfolio` の `azure-demo` 環境を信頼する OIDC のフェデレーションを設定します。実行時の ID に ACR の成果物を読み取る権限、6つの Container App を更新・参照する権限、仕様書の Static Web App の参照・配置トークン取得・リリースタグ更新に必要な権限を割り当てます。[Azure Login での OIDC 認証](https://learn.microsoft.com/azure/developer/github/connect-from-azure-openid-connect)
4. GitHub の同じ環境に次の変数を登録します。

| GitHub 環境変数 | 設定する値 |
| --- | --- |
| `AZURE_CLIENT_ID` | フェデレーションを設定した Azure ID のクライアント ID |
| `AZURE_TENANT_ID` | Microsoft Entra テナント ID |
| `AZURE_SUBSCRIPTION_ID` | 配置先の Azure サブスクリプション ID |
| `KIZAMU_REGISTRY_NAME` | ACR リソース名 |
| `KIZAMU_DOCUMENTATION_SITE_ID` | 仕様書の Static Web App のリソース ID |
| `KIZAMU_RESOURCE_GROUP` | Container Apps のリソースグループ名 |
| `KIZAMU_CONTAINER_APP_NAMES` | 6つの役割から Container App のリソース名への JSON オブジェクト |

`KIZAMU_CONTAINER_APP_NAMES` の値は、次の形式で実際のリソース名を設定します。

```json
{
  "aspnetApi": "example-api-dotnet",
  "nodeApi": "example-api-node",
  "blazorAspnet": "example-blazor-dotnet",
  "blazorNode": "example-blazor-node",
  "reactAspnet": "example-react-dotnet",
  "reactNode": "example-react-node"
}
```

## 手動実行

**Actions → Release Kizamu → Run workflow** で `main` を選びます。`commit` が空欄なら最新のリリース候補を使います。版を指定するときは、ACR に発行済みの Kizamu のコミット SHA を40桁で入力します。

```powershell
gh workflow run release-kizamu.yml --ref main
```

日次実行と手動実行は同じ配置先を使うため、同時に実行されません。実行中の配置は続行し、待機中の実行は新しい実行で置き換わる場合があります。[GitHub Actions の同時実行制御](https://docs.github.com/ja/actions/how-tos/write-workflows/choose-when-workflows-run/control-workflow-concurrency)
