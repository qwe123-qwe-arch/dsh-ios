import SwiftUI

struct RootView: View {
    var body: some View {
        TabView {
            BrowserView()
                .tabItem { Label("文件", systemImage: "folder") }

            ConsoleView()
                .tabItem { Label("控制台", systemImage: "terminal") }

            AboutView()
                .tabItem { Label("关于", systemImage: "info.circle") }
        }
        .tint(.indigo)
    }
}

struct AboutView: View {
    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("DSH Pocket")
                            .font(.title3.bold())
                        Text("把 DSH 最核心的那一层搬到手机：一个能真正读写本机文件的工作区，加一个命令行界面，agent 要做的文件操作这里都能落地。")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }

                Section("能做什么") {
                    bullet("浏览、新建、重命名、删除、复制、导出文件")
                    bullet("内置文本编辑器，改完直接保存")
                    bullet("图片预览，按名称搜索")
                    bullet("控制台执行 ls / cd / cat / write / mv 等 15 条命令")
                    bullet("授权访问「文件」App 里其它目录")
                }

                Section("边界") {
                    Text("iOS 不允许第三方 App 访问整机文件系统。这里能动的是 App 自己的目录，和你手动授权的文件夹；系统目录和其他 App 的私有数据碰不到。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("关于引擎") {
                    Text("完整版 DSH 要在手机里跑 Node、Python、git 和 FFmpeg（参考 fish-pocket 的做法），那是另一个量级的工程。这一版只保留文件层和控制台，能编、能装、能立刻用。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("版本") {
                    HStack {
                        Text("版本号")
                        Spacer()
                        Text("1.0").foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("签名")
                        Spacer()
                        Text("未签名，需自签安装").foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("关于")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .font(.caption)
                .foregroundStyle(.indigo)
                .padding(.top, 2)
            Text(text)
                .font(.footnote)
        }
    }
}
