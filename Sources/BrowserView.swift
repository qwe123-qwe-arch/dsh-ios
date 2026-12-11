import SwiftUI
import UniformTypeIdentifiers

// MARK: - 命名弹窗数据

struct NameSheet: Identifiable {
    enum Kind {
        case newFolder
        case newFile
        case rename(FileEntry)
    }

    let id = UUID()
    let kind: Kind
    let title: String
    let placeholder: String
    let initial: String
}

// MARK: - 主界面

struct BrowserView: View {
    @StateObject private var store = FileStore()

    @State private var nameSheet: NameSheet?
    @State private var showingPicker = false
    @State private var showingSettings = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(store.visibleEntries) { entry in
                    row(for: entry)
                }
                if let error = store.errorMessage {
                    Section {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle(store.title)
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $store.searchText, prompt: "在当前目录搜索")
            .overlay {
                if store.visibleEntries.isEmpty && store.errorMessage == nil {
                    emptyState
                }
            }
            .safeAreaInset(edge: .bottom) {
                bottomBar
            }
            .toolbar { toolbarContent }
            .navigationDestination(isPresented: $showingSettings) {
                SettingsView(store: store)
            }
            .sheet(item: $nameSheet) { sheet in
                NameInputSheet(title: sheet.title, placeholder: sheet.placeholder, initial: sheet.initial) { value in
                    switch sheet.kind {
                    case .newFolder:
                        store.makeFolder(named: value)
                    case .newFile:
                        store.makeTextFile(named: value)
                    case .rename(let entry):
                        store.rename(entry, to: value)
                    }
                }
            }
            .fileImporter(isPresented: $showingPicker, allowedContentTypes: [.folder], allowsMultipleSelection: false) { result in
                switch result {
                case .success(let urls):
                    if let url = urls.first {
                        BookmarkStore.add(url)
                        store.openRoot(url)
                    }
                case .failure(let error):
                    store.errorMessage = "授权失败：" + error.localizedDescription
                }
            }
        }
    }

    // MARK: 行

    @ViewBuilder
    private func row(for entry: FileEntry) -> some View {
        if entry.isDirectory {
            Button {
                store.open(entry)
            } label: {
                FileRow(entry: entry)
            }
            .buttonStyle(.plain)
            .modifier(FileRowActions(entry: entry, store: store, nameSheet: $nameSheet))
        } else if entry.isImage {
            NavigationLink {
                ImageViewerView(url: entry.url)
            } label: {
                FileRow(entry: entry)
            }
            .modifier(FileRowActions(entry: entry, store: store, nameSheet: $nameSheet))
        } else {
            NavigationLink {
                TextFileView(url: entry.url)
            } label: {
                FileRow(entry: entry)
            }
            .modifier(FileRowActions(entry: entry, store: store, nameSheet: $nameSheet))
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "folder")
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(.quaternary)
            Text(store.searchText.isEmpty ? "这个目录是空的" : "没有匹配的文件")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var bottomBar: some View {
        HStack(spacing: 12) {
            Button {
                store.goUp()
            } label: {
                Label("上级", systemImage: "chevron.up")
                    .font(.footnote)
            }
            .disabled(!store.canGoUp)

            Text(store.currentURL.path)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.head)
                .frame(maxWidth: .infinity, alignment: .center)

            Text("\(store.visibleEntries.count) 项")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(.bar)
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                Button {
                    nameSheet = NameSheet(kind: .newFolder, title: "新建文件夹", placeholder: "文件夹名称", initial: "")
                } label: {
                    Label("新建文件夹", systemImage: "folder.badge.plus")
                }
                Button {
                    nameSheet = NameSheet(kind: .newFile, title: "新建文本", placeholder: "文件名（自动补 .txt）", initial: "")
                } label: {
                    Label("新建文本文件", systemImage: "doc.badge.plus")
                }
                Button {
                    showingPicker = true
                } label: {
                    Label("访问其它目录", systemImage: "externaldrive.badge.plus")
                }
            } label: {
                Image(systemName: "plus.circle.fill")
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                showingSettings = true
            } label: {
                Image(systemName: "gearshape")
            }
        }
    }
}

// MARK: - 行视图

struct FileRow: View {
    let entry: FileEntry

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: entry.iconName)
                .font(.system(size: 21))
                .foregroundStyle(entry.isDirectory ? Color.accentColor : Color.secondary)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 3) {
                Text(entry.name)
                    .font(.body)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(entry.sizeText + " · " + entry.modified.formatted(date: .numeric, time: .shortened))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            if entry.isDirectory {
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
        .contentShape(Rectangle())
        .padding(.vertical, 2)
    }
}

// MARK: - 行操作（滑动 / 长按）

struct FileRowActions: ViewModifier {
    let entry: FileEntry
    @ObservedObject var store: FileStore
    @Binding var nameSheet: NameSheet?

    func body(content: Content) -> some View {
        content
            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                Button(role: .destructive) {
                    store.delete(entry)
                } label: {
                    Label("删除", systemImage: "trash")
                }
                Button {
                    rename()
                } label: {
                    Label("重命名", systemImage: "pencil")
                }
                .tint(.orange)
            }
            .contextMenu {
                Button {
                    rename()
                } label: {
                    Label("重命名", systemImage: "pencil")
                }
                Button {
                    store.duplicate(entry)
                } label: {
                    Label("复制副本", systemImage: "doc.on.doc")
                }
                ShareLink(item: entry.url) {
                    Label("导出/分享", systemImage: "square.and.arrow.up")
                }
                Divider()
                Button(role: .destructive) {
                    store.delete(entry)
                } label: {
                    Label("删除", systemImage: "trash")
                }
            }
    }

    private func rename() {
        nameSheet = NameSheet(kind: .rename(entry), title: "重命名", placeholder: "新名称", initial: entry.name)
    }
}

// MARK: - 命名输入

struct NameInputSheet: View {
    let title: String
    let placeholder: String
    let initial: String
    let onCommit: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var text: String = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField(placeholder, text: $text)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("确定") {
                        onCommit(text)
                        dismiss()
                    }
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .presentationDetents([.height(200)])
        .onAppear { text = initial }
    }
}
