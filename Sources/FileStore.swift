import Foundation
import Combine
import UniformTypeIdentifiers

// MARK: - 文件条目

struct FileEntry: Identifiable, Hashable {
    let url: URL
    let isDirectory: Bool
    let size: Int64
    let modified: Date
    let contentType: UTType?

    var id: String { url.path }
    var name: String { url.lastPathComponent }

    var isImage: Bool {
        if let type = contentType { return type.conforms(to: .image) }
        let ext = url.pathExtension.lowercased()
        return ["png", "jpg", "jpeg", "heic", "gif", "webp", "bmp"].contains(ext)
    }

    var isText: Bool {
        if let type = contentType {
            return type.conforms(to: .text) || type.conforms(to: .sourceCode) || type.conforms(to: .json)
        }
        let ext = url.pathExtension.lowercased()
        return ["txt", "md", "json", "swift", "js", "css", "html", "htm", "csv", "log", "xml", "yml", "yaml", "ini", "conf", "plist"].contains(ext)
    }

    var iconName: String {
        if isDirectory { return "folder.fill" }
        if isImage { return "photo.fill" }
        if isText { return "doc.text.fill" }
        return "doc.fill"
    }

    var sizeText: String {
        if isDirectory { return "文件夹" }
        return ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }
}

// MARK: - 外部目录授权记录

enum BookmarkStore {
    private static let key = "nvmax.bookmarks.v1"

    static func load() -> [URL] {
        guard let datas = UserDefaults.standard.array(forKey: key) as? [Data] else { return [] }
        var urls: [URL] = []
        for data in datas {
            var stale = false
            if let url = try? URL(resolvingBookmarkData: data, bookmarkDataIsStale: &stale) {
                urls.append(url)
            }
        }
        return urls
    }

    static func add(_ url: URL) {
        guard let data = try? url.bookmarkData() else { return }
        var datas = UserDefaults.standard.array(forKey: key) as? [Data] ?? []
        if let exist = datas.firstIndex(of: data) {
            datas.remove(at: exist)
        }
        datas.append(data)
        UserDefaults.standard.set(datas, forKey: key)
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: key)
    }
}

// MARK: - 文件引擎

final class FileStore: ObservableObject {
    @Published var rootURL: URL
    @Published var stack: [URL] = []
    @Published var entries: [FileEntry] = []
    @Published var errorMessage: String?
    @Published var searchText: String = ""

    private let fm = FileManager.default
    private var scopedURL: URL?

    static func documentsURL() -> URL {
        if let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
            return url
        }
        return URL(fileURLWithPath: NSHomeDirectory())
    }

    init() {
        rootURL = FileStore.documentsURL()
        reload()
    }

    var currentURL: URL { stack.last ?? rootURL }

    var canGoUp: Bool { !stack.isEmpty }

    var title: String {
        if currentURL.standardizedFileURL.path == FileStore.documentsURL().standardizedFileURL.path {
            return "我的文件"
        }
        let name = currentURL.lastPathComponent
        return name.isEmpty ? "文件" : name
    }

    var visibleEntries: [FileEntry] {
        let keyword = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !keyword.isEmpty else { return entries }
        return entries.filter { $0.name.localizedCaseInsensitiveContains(keyword) }
    }

    func reload() {
        let target = currentURL
        let keys: [URLResourceKey] = [.isDirectoryKey, .fileSizeKey, .contentModificationDateKey, .contentTypeKey]
        var list: [FileEntry] = []
        do {
            let items = try fm.contentsOfDirectory(at: target, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])
            for item in items {
                let values = try? item.resourceValues(forKeys: Set(keys))
                list.append(FileEntry(url: item,
                                      isDirectory: values?.isDirectory ?? false,
                                      size: Int64(values?.fileSize ?? 0),
                                      modified: values?.contentModificationDate ?? Date(),
                                      contentType: values?.contentType))
            }
            entries = list.sorted { lhs, rhs in
                if lhs.isDirectory != rhs.isDirectory { return lhs.isDirectory }
                return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            }
            errorMessage = nil
        } catch {
            entries = []
            errorMessage = "读取失败：" + error.localizedDescription
        }
    }

    func open(_ entry: FileEntry) {
        guard entry.isDirectory else { return }
        stack.append(entry.url)
        searchText = ""
        reload()
    }

    func goUp() {
        guard !stack.isEmpty else { return }
        stack.removeLast()
        reload()
    }

    func openRoot(_ url: URL) {
        if let old = scopedURL, old != url {
            old.stopAccessingSecurityScopedResource()
        }
        scopedURL = url
        _ = url.startAccessingSecurityScopedResource()
        stack.removeAll()
        searchText = ""
        rootURL = url
        reload()
    }

    func openAppFolder() {
        scopedURL?.stopAccessingSecurityScopedResource()
        scopedURL = nil
        stack.removeAll()
        searchText = ""
        rootURL = FileStore.documentsURL()
        reload()
    }

    // MARK: 操作

    func makeFolder(named raw: String) {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        let target = currentURL.appendingPathComponent(name, isDirectory: true)
        do {
            try fm.createDirectory(at: target, withIntermediateDirectories: true)
            reload()
        } catch {
            errorMessage = "新建失败：" + error.localizedDescription
        }
    }

    func makeTextFile(named raw: String) {
        var name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        if !name.contains(".") { name += ".txt" }
        let target = currentURL.appendingPathComponent(name)
        if fm.fileExists(atPath: target.path) {
            errorMessage = "同名文件已存在"
            return
        }
        do {
            try Data().write(to: target, options: .atomic)
            reload()
        } catch {
            errorMessage = "新建失败：" + error.localizedDescription
        }
    }

    func rename(_ entry: FileEntry, to raw: String) {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name != entry.name else { return }
        let target = entry.url.deletingLastPathComponent().appendingPathComponent(name)
        if fm.fileExists(atPath: target.path) {
            errorMessage = "同名项目已存在"
            return
        }
        do {
            try fm.moveItem(at: entry.url, to: target)
            reload()
        } catch {
            errorMessage = "重命名失败：" + error.localizedDescription
        }
    }

    func delete(_ entry: FileEntry) {
        do {
            try fm.removeItem(at: entry.url)
            reload()
        } catch {
            errorMessage = "删除失败：" + error.localizedDescription
        }
    }

    func duplicate(_ entry: FileEntry) {
        let folder = entry.url.deletingLastPathComponent()
        let ext = entry.url.pathExtension
        let base = entry.url.deletingPathExtension().lastPathComponent
        var candidate = ext.isEmpty ? base + " 副本" : base + " 副本." + ext
        var index = 2
        while fm.fileExists(atPath: folder.appendingPathComponent(candidate).path) {
            candidate = ext.isEmpty ? "\(base) 副本 \(index)" : "\(base) 副本 \(index).\(ext)"
            index += 1
        }
        do {
            try fm.copyItem(at: entry.url, to: folder.appendingPathComponent(candidate))
            reload()
        } catch {
            errorMessage = "复制失败：" + error.localizedDescription
        }
    }
}
