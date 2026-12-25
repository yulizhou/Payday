# Payday 开发指南

[返回首页](../README.md) · [使用指南](guide.md)

## 构建和运行

项目使用 SwiftPM、SwiftUI 和 AppKit，最低支持 macOS 14。安装 Xcode 并选好命令行工具后，在项目根目录运行以下命令即可构建。也可以用 Xcode 打开 `Package.swift`。

```sh
./script/build_and_run.sh --build
open dist/Payday.app
```

| 命令参数 | 行为 |
| --- | --- |
| `--build` | 构建 Release 版到 `dist/Payday.app`，不安装、不启动 |
| `--install` | 安装或更新 `/Applications/Payday.app`，启动并检查菜单栏 |
| 无参数 | 构建并启动，存在同标识的安装版时将更新该版本 |
| `--verify` | 与无参数相同，并检查菜单栏按钮是否有可见位置、是否已加载排班 |
| `--debug` | 单独构建调试版并用 LLDB 打开，不覆盖安装版 |

验证信息不含金额、屏幕名称或坐标，无法判断 Bartender 是否收起了图标。安装脚本不会覆盖应用标识不同的同名应用。请先保存正在编辑的设置再运行安装或重启命令。

## 测试和预览

```sh
swift test
PAYDAY_PREVIEWS="$PWD/.build/previews" swift test
```

第二条命令需要桌面会话，会在独立的偏好设置中使用示例工资，测试菜单栏和详情页并导出 sRGB 预览图。再设置 `PAYDAY_MOVIE=1` 可将 7 秒动画按每秒 24 帧导出到预览目录的 `frames/`。未指定预览目录时会跳过桌面交互和预览导出。

比对日历服务历史响应的测试需要可选的本地样本。设置 `PAYDAY_CALENDAR_FIXTURES` 指向存放 `nateCDN-2026.json`、`nateCDN-2027.json` 和 `all-2026.json` 至 `all-2028.json` 的目录。未提供时跳过这一项，测试不会在线下载样本。

## 本地打包

```sh
./script/release.sh
```

脚本在 `dist/` 生成带版本号的 ZIP 和 SHA-256 校验文件。发布 GitHub Release 时，请上传 `dist/latest/` 中对应架构的 ZIP 和校验文件，保留文件名以便首页的下载链接始终指向最新正式版。它会检查本机路径，仅打包应用可执行文件、图标、应用信息、许可、隐私说明和签名，并在解压后验证签名。打包不会安装或上传应用。

脚本使用本机临时签名（ad hoc），没有 Developer ID 签名和 Apple 公证。从网上下载的应用可能被 macOS 拦截。如需通过 macOS 默认的站外应用安全检查，请使用 Developer ID 签名并完成 Apple 公证。

## 发布契约

- 仓库为 `yulizhou/Payday`，应用标识为 `app.payday.menubar`。在 `script/build_and_run.sh` 中维护 `VERSION` 和 `BUILD`。正式版标签为 `vX.Y.Z`，三段十进制数字均不能有多余前导零。若本地已有同名标签，必须指向 HEAD。
- ZIP 顶层只有一个 `Payday.app`，包内不能有符号链接。ZIP 最大 50 MiB，解压后文件总计最大 128 MiB。按实际架构发布 `Payday-macOS-arm64.zip` 或 `Payday-macOS-x86_64.zip` 以及各自的同名 `.sha256` 文件。通用包为两种架构各提供一份。
- 客户端从最新校验文件的重定向获取版本，再从固定标签下载 ZIP。校验文件为单行 `shasum -a 256` 输出，只写文件名。不要替换已发布的资产，修复请发新版本。校验文件和安装包来自同一发布源，临时签名可检查内容完整性和标识，不能证明发布者身份。

发布前确认工作区干净、版本和构建号正确、标签与提交一致。运行测试和打包脚本，核对架构、最低系统版本、解压目录、签名和校验文件。用隔离的旧版副本检查更新提示、设置未保存时的重启行为及失败恢复。确认远端标签已就绪后，按脚本提示上传 `dist/latest/` 的全部文件。发布后检查 latest 链接能跳转到正确的版本标签和架构。调试构建和 `--verify` 启动不会自动检查更新。
