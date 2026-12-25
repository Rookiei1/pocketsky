# PocketSky 发布说明

公开源码仓库：`https://github.com/Rookiei1/pocketsky`，默认分支 `main`。  
技术支持页：`https://rookiei1.github.io/pocketsky/`  
隐私政策页：`https://rookiei1.github.io/pocketsky/privacy.html`

## 应用身份与配置

| 项目 | 值 |
| --- | --- |
| 商店名称 | `PocketSky - 3D Weather` |
| App Store Connect App ID | `6851974579` |
| 平台 / 主语言 | iOS / English (U.S.) |
| Team ID | `NGV55K28X8` (`Kun Yang`) |
| 主 App Bundle ID | `com.rookiei1.pocketsky`（Capabilities: **WeatherKit** 双页 + **App Groups** `group.com.rookiei1.pocketsky`） |
| 小组件 Bundle ID | `com.rookiei1.pocketsky.widget`（Capabilities: **App Groups** `group.com.rookiei1.pocketsky`） |
| SKU | `pocketsky-iphone-001` |
| Scheme | `PocketSky` |
| 最低系统 | iOS 17.0 |
| 出口合规 | `ITSAppUsesNonExemptEncryption = false` |
| 已验证工具链 | `macos-15` 显式 Xcode 26.x / iOS 26 SDK、Ruby 3.3、`fastlane 2.241.0`、`xcodegen` |

## 首次 TestFlight 发布记录

- **版本 / 构建号**：`1.0.0 (5)`
- **构建源码 commit**：`8469472`
- **双目标签名与包体校验**：Archive 与 Exported IPA 的 `PocketSky.app` + `PlugIns/PocketSkyWidget.appex` 签名、Team、WeatherKit 与 App Group 权限均通过 `ci/verify_release.py`
- **TestFlight 上传与 Apple 处理**：成功接收并完成处理（`Successfully finished processing the build 1.0.0 - 5 for IOS`）
- **成功运行记录**：
  - 只读诊断 `diagnose`：[actions/runs/51754534075](https://github.com/Rookiei1/pocketsky/actions/runs/51754534075)
  - 正式构建上传 `release`：[actions/runs/51756149861](https://github.com/Rookiei1/pocketsky/actions/runs/51756149861)
  - 7 世界模拟器渲染验收：[actions/runs/51736618581](https://github.com/Rookiei1/pocketsky/actions/runs/51736618581)
- **当前边界**：Apple 已完成处理；新 App 需在 App Store Connect → TestFlight 配置内部测试组并加入测试者后即可真机安装。外部 Beta 审核与正式 App Store 上架尚未提交。

## 签名与保留 Secrets 映射

- 复用已有分发证书 `WUS3HDT696`（不新建、不撤销证书）。
- 私有签名仓库：`Rookiei1/nofap-signing`，分支 `signing-assets-v2`，通过独立只读 Deploy Key（`pocketsky-readonly`）读取。
- 仓库 Secrets（仅保留名称，禁止入库或打印明文）：
  - `ASC_KEY_ID`
  - `ASC_ISSUER_ID`
  - `ASC_PRIVATE_KEY`
  - `MATCH_PASSWORD_NEXT`（工作流映射为 fastlane `MATCH_PASSWORD`）
  - `SIGNING_CERTIFICATE_ID`
  - `SIGNING_STORE_URL`
  - `SIGNING_DEPLOY_KEY`

## 下次发布入口

GitHub → **Actions → TestFlight → 分支 `main` → Run workflow**：
- `diagnose`：只读核对 Apple 注册与已有证书。
- `bootstrap`：校验并准备主 App 与小组件 App Store 描述文件。
- `release`：运行单元测试 → 双目标签名归档 → `ci/verify_release.py` 校验 → 上传 TestFlight 并等待 Apple 处理。
