# Remake Android 壳工程

人生重开模拟器（[wfxs666/remake](https://github.com/wfxs666/remake)）的轻量原生 WebView 壳，不依赖 Gradle / Capacitor / AndroidX，直接用 Android SDK 命令行工具编译签名。

## 版本信息

| 项目 | 值 |
| --- | --- |
| 包名 | `com.wfxs666.remake` |
| 应用名 | 人生重开模拟器 |
| versionName | 3.0.2 |
| versionCode | 30002 |
| minSdk / targetSdk | 26（Android 8.0）/ 35 |
| 编译 SDK | android-36，build-tools 35.0.0 |
| 成品 | `release/remake-v3.0.2.apk` |

## 上游来源

- 上游：`https://github.com/VickScarlet/remake` `main` @ `57cbf20`（2026-12-25，含 v3.0.0 之后的提交）
- 已合并进 fork `wfxs666/remake` 的 `main`，保留了 fork 原有的本地修改（Map.groupBy polyfill、favicon、vite 配置、talent 修复、bili-toy 云兜底）。
- 网页资源来自仓库根目录 `apps/web/dist`（`pnpm build:data` + `pnpm build:web`）。

## 工作方式

- `MainActivity.java` 通过 `shouldInterceptRequest` 把 `https://appassets.remake.local/` 的请求映射到 APK 内置 `assets/www/`，离线加载打包后的 Vite 构建（含 JS 模块、CSS、数据分包）；未匹配的路径回退到 `index.html`。
- WebView 开启 JavaScript 与 DOM Storage（存档在 `localStorage`），禁用文件访问与混合内容；外部链接（GitHub 按钮）交给系统浏览器。
- 适配 Android 15+ 强制 edge-to-edge：通过 `WindowInsets` 为状态栏、导航栏、刘海与输入法留白；跟随系统深色/浅色主题设置启动背景与状态栏图标颜色。系统栏控制器在 `setContentView()` 之后通过 DecorView 获取，修复 Android 17 上启动时的 `NullPointerException`（3.0.2）。
- 返回键先走 WebView 历史，再退出。
- 图标由 `apps/web/public/favicon.ico` 生成各密度 mipmap。

## 重新构建

需要：JDK 17+、Android SDK（platform `android-36`、build-tools `35.0.0`）、Python 3 + Pillow（仅重生成图标时需要）。

```powershell
# 仓库根目录：安装依赖并构建网页
pnpm install --no-frozen-lockfile
pnpm build:data
pnpm build:web

# 打包并签名 APK（产物在 android/release/）
cd android
powershell -ExecutionPolicy Bypass -File build.ps1
```

脚本参数：`-WebDist <vite dist 路径>`、`-VersionName <版本名>`、`-VersionCode <版本号>`、`-JdkHome <JDK 路径>`、`-AndroidSdk <SDK 根目录>`。JDK 与 SDK 也可通过 `JAVA_HOME`、`ANDROID_HOME` 指定。

新增上游提交后如需升级版本号，修改 `AndroidManifest.xml` 中的 `versionCode`/`versionName` 和 `build.ps1` 里的默认 `VersionName` / `VersionCode`。重新生成图标：`python tools/make_icons.py`。

## 签名

- 仓库**不包含**签名密钥库与口令；`android/keystore/` 已被 `.gitignore` 忽略。
- 已发布的 `release/remake-v3.0.2.apk`（及 3.0.1）使用同一把维护者发布密钥签名：别名 `remake`，RSA 2048，证书 DN `CN=wfxs666, OU=Remake, O=wfxs666, C=CN`，证书 SHA-256 `4a0353495d8b1c29cff91b5ad9aaa7bca53a069b79f481c0620f50041dd65c09`。
- 其他人首次运行 `build.ps1` 时如果没有 `keystore/keystore.properties`，脚本会随机生成新口令和新密钥（产物签名会与已发布包不同，不能覆盖安装旧版）。**后续升级必须保留并使用同一把私钥**；无论重装还是升级，手机端都可能需要先卸载旧签名版本。

## 已做校验

- `apksigner verify`：v2、v3 签名通过
- `zipalign -c 4`：通过
- APK 内 11 个网页资源与 `apps/web/dist` 逐文件 SHA-256 一致，zip 路径均为正斜杠
- `classes.dex` 以 STORED 方式存放并对齐
- 无头 Edge 实际加载 dist 页面渲染出首页（标题、横幅、按钮）
- 3.0.2：修复 Android 17（API 37，OnePlus PLK110）启动崩溃 `Window.getInsetsController()` -> `DecorView` 为空导致的 `NullPointerException`；本版本尚未在真机上复测
