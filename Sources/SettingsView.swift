import SwiftUI

struct SettingsView: View {
    @ObservedObject var store: FileStore

    @State private var bookmarks: [URL] = []
    @State private var showingPicker = false

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text("DSH 能读写的范围")
                        .font(.subheadline.bold())
                    Text("iOS 不允许第三方 App 随意访问整机存储。这里能碰到的只有两块：App 自己的文件目录（系统「文件」App 里 → 我的 iPhone → DSH），以及你手动授权过来的文件夹。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 2)
            }

            Section("存储位置") {
                Button {
                    store.openAppFolder()
                } label: {
                    Label("DSH 文件目录", systemImage: "internaldrive")
                }
            }

            Section("已授权目录") {
                ForEach(bookmarks, id: \.absoluteString) { url in
                    Button {
                        store.openRoot(url)
                    } label: {
                        HStack {
                            Image(systemName: "externaldrive")
                            Text(url.lastPathComponent.isEmpty ? url.path : url.lastPathComponent)
                                .lineLimit(1)
                        }
                    }
                }
                Button {
                    showingPicker = true
                } label: {
                    Label("授权一个新目录", systemImage: "plus.circle")
                }
                if bookmarks.isEmpty {
                    Text("还没有授权其它目录")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            Section("关于") {
                HStack {
                    Text("App")
                    Spacer()
                    Text("DSH").foregroundStyle(.secondary)
                }
                HStack {
                    Text("版本")
                    Spacer()
                    Text("1.0").foregroundStyle(.secondary)
                }
                HStack {
                    Text("签名")
                    Spacer()
                    Text("未签名（需自签安装）").foregroundStyle(.secondary)
                }
            }

            Section {
                Button(role: .destructive) {
                    BookmarkStore.clear()
                    bookmarks = []
                } label: {
                    Text("清除授权记录")
                }
            }
        }
        .navigationTitle("设置")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { bookmarks = BookmarkStore.load() }
        .fileImporter(isPresented: $showingPicker, allowedContentTypes: [.folder], allowsMultipleSelection: false) { result in
            if case .success(let urls) = result, let url = urls.first {
                BookmarkStore.add(url)
                bookmarks = BookmarkStore.load()
                store.openRoot(url)
            }
        }
    }
}
