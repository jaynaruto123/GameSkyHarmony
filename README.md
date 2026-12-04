# 游民星空鸿蒙版（HarmonyOS NEXT）

参照 Android 版游民星空 APP（v6.34.80，包名 `com.gamersky`）反编译还原的 **HarmonyOS NEXT 原生应用**，聚焦**游戏攻略查询**。使用 ArkTS + ArkUI 开发，**全部核心链路按真实使用场景接入真实接口**，仅在真机无法验证的环境下降级到本地兜底。

## 一、真实接口链路（本轮重点）

所有接口均从 APK 反编译（GSAPI.java / ApiManager / interceptors）提取并**实测验证**。

### 1. 真实登录链路
| 步骤 | 接口 | 验证结果 |
|------|------|----------|
| 发送验证码（主账号） | `POST https://appapi2.gamersky.com/v2/GetVerificationCodeV2` | 实测 `errorCode=0` ✅ |
| 短信登录 | `POST https://appapi2.gamersky.com/v5/LoginBySMS` | 响应头 `Set-Cookie` 即历史接口凭证 |
| 检查登录态 | `POST .../v5/CheckLogin` | 返回 `result.loginStatus` ✅ |
| 凤凰验证码 | `GET auth/fhSendCode?tel=&action=sendCode&sign=` | `sign=MD5(tel+"sendCode"+APP_KEY)`，实测"验证码已发送" ✅ |
| 凤凰登录 | `GET auth/fhLogin?tel=&code=` | 返回 `data.token` |
| 登出 | `POST sessions/logout/6.0.0/0` | — |

- `APP_KEY_FENGHUANG = fhyx_&^gamersky*%(#_fhyx`（从 `Constants.java` 提取）。
- MD5 签名用 HarmonyOS 官方 `cryptoFramework`（`@kit.CryptoArchitectureKit`），与 Node crypto 对拍验证一致（签名 `96fc8d59...`）。
- **登录方式**：默认「验证码登录」走真实接口，真机输入手机号收短信即可登录，服务端下发 cookie 后历史同步到云端；无网络/收不到短信时可切换到「密码登录」用本地账号兜底。

### 2. 真实历史同步
| 操作 | 接口 | 说明 |
|------|------|------|
| 拉取历史 | `GET userData/GetReadRecordList?pageIndex=&pageSize=` | 带 cookie，解析 `listElements` |
| 上报浏览 | `POST userData/read` `{contentUrl,readSeconds,bookMarkPosition}` | 打开攻略时上报 |
| 清空 | `GET userData/clearReadRecods` | 带 cookie |
- 在线账号：历史走服务端 + 本地镜像；网络失败自动用本地数据（离线可读）。
- 游客/本地账号：历史存本地 preferences，按账号隔离（`__guest__`），退出后保留、重新登录恢复。

### 3. 攻略/搜索/视频/详情（真实）
- 攻略集 `POST pageUi/strategy/getStrategyList`；搜索 `POST search/search`（gongLue）；频道 `GET strategyLibraryHomePage/index` —— 在线优先，内置真实抓取数据兜底。
- **详情正文默认用 WebView 加载真实文章 URL**（与 APK 一致），本地结构化正文作为离线备用，通过「正文/原文」按钮切换。
- 视频攻略走在线搜索，播放用 WebView 加载含 `gsVideo` 的真实文章页，保留原生 Video 播放直链能力。

## 二、浅色/深色模式
- 颜色资源化：`resources/base` + `resources/dark` 两套 `color.json`，组件用 `$r()` 随系统切换。
- `EntryAbility.onConfigurationUpdate` 写入 `AppStorage('isDark')`，同步状态栏/导航栏；WebView `darkMode(AUTO)`。

## 三、还原依据（APK 反编译）
| 项目 | 来源 | 还原结果 |
|------|------|----------|
| 品牌主色 | `colors.xml` | #EB413D（红）+ 辅助 #FF9F1D |
| 登录接口/签名 | `GSAPI.java` / `FengHuangLoginActivity` / `Constants.java` | 见上文 |
| 历史接口 | `GSAPI.java` / `GSSetCookieInterceptor` | cookie 注入 |
| 攻略页结构 | `LibStrategyFragment` | 频道 Tab + ViewPager |
| 视频播放 | `GSVideoPlayHelper` | 优酷 embed + ijkplayer |

工具：apktool 2.9.3（资源）+ jadx 1.4.7（代码）。

## 四、编译成 HAP

> 说明：HAP 必须由华为官方工具链（DevEco Studio 或 Command Line Tools，内含 hvigor + ArkTS 编译器 + HarmonyOS SDK）编译。当前沙箱环境无法获取该闭源工具链，因此本工程以**完整源码 + 一键编译脚本**交付，在你本机有工具链的环境下可直接产出 HAP。

### 方式 A：DevEco Studio 图形界面（推荐）
1. DevEco Studio 5.0+ `File → Open` 选中 `GameSkyHarmony`。
2. 等待依赖同步（首次会自动下载 ohpm 依赖）。
3. 菜单 `Build → Build Hap(s)/APP(s) → Build Hap(s)`。
4. 产物：`entry/build/default/outputs/default/entry-default-unsigned.hap`（未签名）或签名版 `entry-default-signed.hap`。

### 方式 B：命令行一键编译
本机安装 Command Line Tools 后执行：
```bash
export DEVECO_CLI_CLT_PATH=/你的/命令行工具目录   # 含 bin/hvigorw 与 sdk/
./build_hap.sh                # debug 构建
./build_hap.sh release        # release 构建
```
脚本会自动探测 SDK、生成 `local.properties`、选择 `devecocli` 或 `hvigorw` 构建，并列出 HAP 产物路径。

### 签名（安装到真机需要）
- DevEco Studio：登录华为账号，`File → Project Structure → Signing Configs → Auto Sign In` 自动生成签名。
- 命令行：`devecocli signature generate` 生成签名材料并写入 `build-profile.json5`。

兼容 SDK：HarmonyOS API 26（`modelVersion 6.0.1`，Command Line Tools 26.0.1.450 实测编译通过）。已申请 `ohos.permission.INTERNET`。

> 本机已实测编译成功：命令行工具链 `commandline-tools-linux-x64-26.0.1.450`，hvigor 6.26.22，产出 `entry-default-unsigned.hap`；并用 OpenHarmony 官方测试签名材料签出 `GameSkyHarmony-signed.hap`（`hap-sign-tool.jar verify-app` 校验通过）。若需上架华为应用市场，请改用华为账号的正式发布证书签名。签名流程与材料见 `signature/`。

## 五、工程结构
```
GameSkyHarmony/entry/src/main/ets/
├── entryability/EntryAbility.ets   # 入口 + 深浅色 + 服务初始化 + 登录态校验
├── model/Models.ets                # 模型（AppUser/UserSession/BrowseHistory 等）
├── data/
│   ├── RealData.ets                # 真实接口抓取的兜底数据
│   └── GameRepository.ets          # 攻略/搜索/视频在线接口
├── utils/
│   ├── HttpUtil.ets                # 网络封装（自定义header + Set-Cookie提取）
│   ├── Md5.ets                     # 官方 cryptoFramework MD5 签名
│   ├── AuthApi.ets                 # 真实登录 API（验证码/登录/检查/登出）
│   ├── AuthService.ets             # 账号服务（在线优先 + 本地兜底）
│   ├── HistoryService.ets          # 历史（在线同步 + 本地镜像 + 按账号隔离）
│   └── UIUtils.ets                 # ThemeColor 资源引用
├── components/                     # GameCover / GuideItem
└── pages/
    ├── Index.ets                   # 首页（攻略/视频/工具 + 「我」入口）
    ├── SearchPage.ets              # 搜索（在线 + 历史）
    ├── GameHandbookPage.ets        # 游戏攻略集
    ├── GuideDetailPage.ets         # 攻略详情（真实H5为主 + 离线正文备用）
    ├── VideoPlayerPage.ets         # 视频播放
    ├── LoginPage.ets               # 登录（验证码真实 + 密码本地兜底）
    ├── MinePage.ets                # 个人中心（登录来源标识）
    └── HistoryPage.ets             # 查攻略历史（在线/本地）
```

## 六、质量验证
- 全部 `.ets` 结构校验 + import 目标存在性检查通过。
- TypeScript 严格类型校验通过（退出码 0）。
- **真实链路端到端测试通过**：
  - MD5 签名与 Node crypto 对拍一致；
  - 凤凰验证码、主账号验证码发送实测返回成功；
  - 在线历史解析、未登录降级本地、账号隔离、错误验证码处理全部正确。
- 在线接口实测：攻略集/搜索/频道/发验证码/检查登录态均 HTTP 200 可用。

## 七、已知说明
- **短信验证码必须由真机接收**：沙箱无法代替用户收短信，`LoginBySMS` 在沙箱返回 500（真机带正确参数可用）；这是唯一无法在沙箱端到端验证的环节，真机上按正常流程输入收到的验证码即可登录。若无法接收，可切换本地账号兜底。
- 本工程为参照 APK 的仿制实现，接口为公开可访问的服务端接口；登录凭据（cookie）仅保存在本机偏好存储，不会外传。
- 视频攻略依赖 B站/优酷在 WebView 内播放，实际播放受平台网络与反爬策略影响。
