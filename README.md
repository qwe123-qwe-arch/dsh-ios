# DSH（iOS 文件管理内核）

一个纯 SwiftUI 的 iOS 文件管理 App，用 GitHub Actions 的 macOS runner 编译成**未签名 ipa**。

## 能干什么

- 浏览、修改 App 自己的文件目录（系统「文件」App 里能看到：我的 iPhone → DSH）
- 通过文件夹授权，访问「文件」App 里其它可见目录（iCloud Drive、其它 App 共享目录、外接盘）
- 新建文件夹、新建文本、重命名、删除、复制副本、导出分享
- 内置文本编辑器（UTF-8 / Latin-1 兼容保存）
- 图片预览、按名称搜索、显示大小与修改时间

## iOS 的硬限制

非越狱 App 拿不到整机文件系统权限。这个 App 只能操作：

1. 自己的沙盒目录
2. 用户手动授权的文件夹（security-scoped bookmark）
3. 通过系统分享面板导出的文件

系统目录、其它 App 的私有目录一律碰不到，这是 iOS 平台规则，不是实现问题。

## 构建

推送到 `main` 自动跑 `.github/workflows/build-ipa.yml`：

1. 装 XcodeGen → 生成 `NVMAX.xcodeproj`
2. `xcodebuild` 以 `CODE_SIGNING_ALLOWED=NO` 编译 Release
3. `Payload/NVMAX.app` 压缩成 `DSH V1.0.ipa`
4. 上传 Actions artifact，并挂到 Release `v1.0`

## 安装

ipa 未签名，需要自签工具（Sideloadly / ESign / AltStore / TrollStore 等）重签后安装。
