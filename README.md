# MySpotify Installer

把 [margbug01/MySpotify](https://github.com/margbug01/MySpotify)（非官方 Spotify 桌面客户端）发布的 Windows 便携 zip 自动封装成标准 Windows 安装程序的仓库。

**English**: This repo automatically repackages the portable Windows build of [MySpotify](https://github.com/margbug01/MySpotify) into a standard Windows installer (Inno Setup) and publishes it under Releases. The application payload is never modified.

## 为什么需要它

上游 release 只提供便携 zip（解压即用），不提供安装程序。本仓库补一个安装包形态：开始菜单快捷方式、桌面图标（可选）、干净卸载、自动补装 WebView2 运行时。

## 自动化

`.github/workflows/build-installer.yml` 每 3 小时检查一次上游最新 release：

1. 上游发布了新版本（本仓库还没有对应 tag 的 release）→ 触发打包；
2. 下载上游 `MySpotify-<版本>-windows-amd64.zip` 并按上游 `SHA256SUMS` 校验；
3. Inno Setup 编译安装包（版本号取自上游 tag）；
4. 以相同的 tag 发布到本仓库 Releases，附安装包与其 SHA256。

每个 release 的说明里都记录了上游版本、源码提交哈希与校验和，可回溯到上游的原始构建。

## 安装

到 [Releases](https://github.com/dhicoc/MySpotify-Installer/releases) 下载 `MySpotify-<版本>-windows-x64-setup.exe`：

- 系统要求：Windows 10/11 x64；
- 缺少 WebView2 运行时时（Win11 一般自带），安装程序会在安装过程中自动从微软官网下载 [Evergreen 运行时](https://developer.microsoft.com/microsoft-edge/webview2/)，已安装则跳过；
- 默认安装到 `C:\Program Files\MySpotify`，可在向导中修改；
- 卸载走「设置 > 应用」或开始菜单卸载项，不会删除应用的用户数据。

## 与自更新的关系

应用本体未做任何修改，「设置 > 关于」内的自更新仍然可用。便携包自更新写回 Program Files 需要管理员权限；如自更新失败，直接下载本仓库的新版安装包覆盖安装即可（同一 AppId，原地升级不丢数据）。

## 构成与许可

- `installer/myspotify.iss`：Inno Setup 6 脚本（安装逻辑、WebView2 检测/安装）；
- `.github/workflows/build-installer.yml`：打包与发布自动化；
- 应用程序文件全部来自上游 release，未做修改。MySpotify 由 margbug01 开发，[AGPL-3.0](https://github.com/margbug01/MySpotify/blob/main/LICENSE) 授权；
- 本项目与 Spotify 及上游作者均无关联，仅做打包分发。名称 MySpotify 归上游项目所有。
