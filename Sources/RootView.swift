import SwiftUI

struct RootView: View {
    var body: some View {
        TabView {
            ChatView()
                .tabItem { Label("对话", systemImage: "bubble.left.and.bubble.right") }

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
                        Text("把 DSH 最核心的那一层搬到手机：一个能真正读写本机文件的工作区，加一个命令行界面，再加一个真能对话的模型入口。")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }

                Section("能做什么") {
                    bullet("对话页接任意 OpenAI 兼容接口，流式输出，Key 存系统钥匙串")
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
                    Text("对话走的是接口推理，模型不在本机跑。想彻底离线，得把 llama.cpp 和 1B–3B 的量化模型塞进包里，安装体积涨 1–2 GB，推理速度也慢一截。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("版本") {
                    HStack {
                        Text("版本号")
                        Spacer()
                        Text("1.1").foregroundStyle(.secondary)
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
