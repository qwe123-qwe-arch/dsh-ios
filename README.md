# DSH Pocket（iOS）

把 DSH 最核心的那一层搬到 iPhone / iPad：**一个能真正读写本机文件的工作区 + 一个命令行界面**。不嵌 Node、Python，不做网页套壳，能编、能装、能立刻用。

## 界面

三个标签页：

- **文件**：浏览目录、新建文件夹/文本、重命名、删除、复制副本、导出分享、文本编辑保存、图片预览、按名称搜索、授权访问「文件」App 里其它目录
- **控制台**：15 条本机命令，直接操作工作区
- **关于**：能力与边界的说明

## 控制台命令

```
pwd  ls [-l]  cd  cat  write  echo >  mkdir  touch  rm  cp  mv  find  tree  du  help
```

所有路径都被限制在工作区根目录内，`..` 越界会被拒绝。

## 目录沙盒

iOS 不允许第三方 App 访问整机文件系统。可操作范围：

1. App 自己的目录（「文件」App → 我的 iPhone → DSH Pocket）
2. 用户手动授权的文件夹（security-scoped bookmark）

系统目录和其他 App 的私有数据碰不到，这是平台规则。

## 构建

推送到 `main` 触发 `.github/workflows/build-ipa.yml`：装 XcodeGen → 生成工程 → `xcodebuild` 无签名 Release → 打包 `DSH Pocket V1.0.ipa` → 上传 artifact 并挂 Release `v1.0`。

本地编（需要 macOS + Xcode）：

```bash
./build-ipa.sh
```

## 安装

ipa 未签名，用 Sideloadly / ESign / AltStore 自签后安装。

## 和完整版 DSH 的差别

完整版 DSH 跑在手机里需要内嵌 Node 24、Python 3.15、libgit2、FFmpeg，重写全部界面（参考 [fish-pocket](https://github.com/imsai-sh/fish-pocket)），那是另一个量级的工程。这一版只做文件层和控制台。
