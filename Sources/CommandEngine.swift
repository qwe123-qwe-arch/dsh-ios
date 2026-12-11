import Foundation

struct CommandResult {
    let ok: Bool
    let text: String
}

/// 本机命令引擎：把 agent 要用的文件能力做成一组可执行命令，
/// 全部限制在工作区根目录内，防止越界访问。
final class CommandEngine {
    private let root: URL
    private var cwd: URL
    private let fm = FileManager.default
    private let dateFormatter = DateFormatter()

    init(root: URL) {
        let standardized = root.standardizedFileURL
        self.root = standardized
        self.cwd = standardized
        dateFormatter.dateFormat = "MM-dd HH:mm"
    }

    var prompt: String {
        let rel = relativePath(cwd)
        return rel.isEmpty ? "/" : "/" + rel
    }

    func run(_ line: String) -> CommandResult {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return CommandResult(ok: true, text: "") }

        // 支持 echo xxx > file 这种重定向写法
        if let range = trimmed.range(of: " > ") {
            let left = String(trimmed[..<range.lowerBound])
            let right = String(trimmed[range.upperBound...]).trimmingCharacters(in: .whitespaces)
            return writeFile(raw: right, content: echoContent(left))
        }

        let tokens = tokenize(trimmed)
        guard let command = tokens.first else { return CommandResult(ok: true, text: "") }
        let args = Array(tokens.dropFirst())

        switch command {
        case "pwd": return CommandResult(ok: true, text: cwd.path)
        case "ls": return ls(args)
        case "cd": return cd(args)
        case "cat": return cat(args)
        case "mkdir": return mkdir(args)
        case "touch": return touch(args)
        case "rm": return rm(args)
        case "cp": return cp(args)
        case "mv": return mv(args)
        case "write": return write(args)
        case "find": return find(args)
        case "tree": return tree(args)
        case "du": return du(args)
        case "help": return CommandResult(ok: true, text: helpText)
        default:
            return fail("未知命令：\(command)。输入 help 看可用命令")
        }
    }

    // MARK: - 命令实现

    private func ls(_ args: [String]) -> CommandResult {
        let long = args.contains("-l")
        let names = args.filter { !$0.hasPrefix("-") }
        let raw = names.first ?? "."
        guard let dir = resolve(raw) else { return fail("路径不在工作区内") }

        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: dir.path, isDirectory: &isDir), isDir.boolValue else {
            return fail("不是目录：\(raw)")
        }
        guard let items = try? fm.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return fail("读不了目录：\(raw)")
        }

        let sorted = items.sorted { lhs, rhs in
            let ld = (try? lhs.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            let rd = (try? rhs.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            if ld != rd { return ld }
            return lhs.lastPathComponent.localizedStandardCompare(rhs.lastPathComponent) == .orderedAscending
        }

        if sorted.isEmpty { return CommandResult(ok: true, text: "（空目录）") }

        if !long {
            return CommandResult(ok: true, text: sorted.map { displayName($0) }.joined(separator: "\n"))
        }

        var lines: [String] = []
        for url in sorted {
            let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .fileSizeKey, .contentModificationDateKey])
            let isDirectory = values?.isDirectory ?? false
            let size = isDirectory
                ? "-"
                : ByteCountFormatter.string(fromByteCount: Int64(values?.fileSize ?? 0), countStyle: .file)
            let date = dateFormatter.string(from: values?.contentModificationDate ?? Date())
            lines.append("\(date)  \(size.padding(toLength: 8, withPad: " ", startingAt: 0))  \(displayName(url))")
        }
        return CommandResult(ok: true, text: lines.joined(separator: "\n"))
    }

    private func cd(_ args: [String]) -> CommandResult {
        let raw = args.first ?? "/"
        if raw == "/" || raw == "~" {
            cwd = root
            return CommandResult(ok: true, text: cwd.path)
        }
        guard let dir = resolve(raw) else { return fail("路径不在工作区内") }
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: dir.path, isDirectory: &isDir), isDir.boolValue else {
            return fail("目录不存在：\(raw)")
        }
        cwd = dir
        return CommandResult(ok: true, text: cwd.path)
    }

    private func cat(_ args: [String]) -> CommandResult {
        guard let raw = args.first else { return fail("用法：cat <文件>") }
        guard let url = resolve(raw) else { return fail("路径不在工作区内") }
        guard let data = try? Data(contentsOf: url) else { return fail("读不了：\(raw)") }
        if data.count > 512 * 1024 { return fail("文件超过 512KB，请用文本编辑器打开") }
        if let text = String(data: data, encoding: .utf8) { return CommandResult(ok: true, text: text) }
        return fail("不是 UTF-8 文本：\(raw)")
    }

    private func mkdir(_ args: [String]) -> CommandResult {
        guard let raw = args.first else { return fail("用法：mkdir <目录>") }
        guard let url = resolve(raw) else { return fail("路径不在工作区内") }
        do {
            try fm.createDirectory(at: url, withIntermediateDirectories: true)
            return CommandResult(ok: true, text: "已创建 \(raw)/")
        } catch {
            return fail("创建失败：\(error.localizedDescription)")
        }
    }

    private func touch(_ args: [String]) -> CommandResult {
        guard let raw = args.first else { return fail("用法：touch <文件>") }
        guard let url = resolve(raw) else { return fail("路径不在工作区内") }
        if !fm.fileExists(atPath: url.path) {
            guard fm.createFile(atPath: url.path, contents: Data()) else {
                return fail("创建失败：\(raw)")
            }
        }
        return CommandResult(ok: true, text: "已就绪 \(raw)")
    }

    private func rm(_ args: [String]) -> CommandResult {
        let targets = args.filter { !$0.hasPrefix("-") }
        guard let raw = targets.first else { return fail("用法：rm <路径>") }
        guard let url = resolve(raw) else { return fail("路径不在工作区内") }
        if url.path == root.path { return fail("不能删除工作区根目录") }
        do {
            try fm.removeItem(at: url)
            return CommandResult(ok: true, text: "已删除 \(raw)")
        } catch {
            return fail("删除失败：\(error.localizedDescription)")
        }
    }

    private func cp(_ args: [String]) -> CommandResult {
        let targets = args.filter { !$0.hasPrefix("-") }
        guard targets.count >= 2 else { return fail("用法：cp <源> <目标>") }
        guard let from = resolve(targets[0]) else { return fail("源路径不在工作区内") }
        guard let to = resolve(targets[1]) else { return fail("目标路径不在工作区内") }
        do {
            try fm.copyItem(at: from, to: to)
            return CommandResult(ok: true, text: "已复制到 \(targets[1])")
        } catch {
            return fail("复制失败：\(error.localizedDescription)")
        }
    }

    private func mv(_ args: [String]) -> CommandResult {
        let targets = args.filter { !$0.hasPrefix("-") }
        guard targets.count >= 2 else { return fail("用法：mv <源> <目标>") }
        guard let from = resolve(targets[0]) else { return fail("源路径不在工作区内") }
        guard let to = resolve(targets[1]) else { return fail("目标路径不在工作区内") }
        do {
            try fm.moveItem(at: from, to: to)
            return CommandResult(ok: true, text: "已移动到 \(targets[1])")
        } catch {
            return fail("移动失败：\(error.localizedDescription)")
        }
    }

    private func write(_ args: [String]) -> CommandResult {
        guard args.count >= 2 else { return fail("用法：write <文件> <内容>") }
        let raw = args[0]
        let content = args.dropFirst().joined(separator: " ")
        return writeFile(raw: raw, content: content)
    }

    private func find(_ args: [String]) -> CommandResult {
        guard let keyword = args.first else { return fail("用法：find <关键词>") }
        var hits: [String] = []
        let enumerator = fm.enumerator(at: cwd, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])
        while let url = enumerator?.nextObject() as? URL {
            if url.lastPathComponent.localizedCaseInsensitiveContains(keyword) {
                hits.append(relativePath(url))
                if hits.count >= 300 { break }
            }
        }
        if hits.isEmpty { return CommandResult(ok: true, text: "没找到匹配项") }
        return CommandResult(ok: true, text: hits.joined(separator: "\n"))
    }

    private func tree(_ args: [String]) -> CommandResult {
        let depth = Int(args.first ?? "3") ?? 3
        var lines: [String] = [prompt]

        func walk(_ dir: URL, _ prefix: String, _ level: Int) {
            guard level < depth else { return }
            guard let items = try? fm.contentsOfDirectory(
                at: dir,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            ) else { return }
            let sorted = items.sorted {
                $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending
            }
            for (index, item) in sorted.enumerated() {
                let isLast = index == sorted.count - 1
                let isDirectory = (try? item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
                lines.append(prefix + (isLast ? "└── " : "├── ") + item.lastPathComponent + (isDirectory ? "/" : ""))
                if isDirectory {
                    walk(item, prefix + (isLast ? "    " : "│   "), level + 1)
                }
            }
        }

        walk(cwd, "", 0)
        return CommandResult(ok: true, text: lines.joined(separator: "\n"))
    }

    private func du(_ args: [String]) -> CommandResult {
        let raw = args.first ?? "."
        guard let dir = resolve(raw) else { return fail("路径不在工作区内") }
        var total: Int64 = 0

        if let enumerator = fm.enumerator(at: dir, includingPropertiesForKeys: [.fileSizeKey], options: [.skipsHiddenFiles]) {
            while let url = enumerator.nextObject() as? URL {
                let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
                total += Int64(size)
            }
        }
        return CommandResult(ok: true, text: ByteCountFormatter.string(fromByteCount: total, countStyle: .file))
    }

    // MARK: - 工具

    private var helpText: String {
        """
        pwd              当前目录
        ls [-l] [目录]    列目录，-l 显示大小和时间
        cd <目录>         切换目录，cd / 回工作区根
        cat <文件>        查看文本内容
        write <文件> <内容>  写入文本（覆盖）
        echo 内容 > 文件   重定向写入
        mkdir <目录>      新建目录
        touch <文件>      新建空文件
        rm <路径>         删除文件或目录
        cp <源> <目标>     复制
        mv <源> <目标>     移动或改名
        find <关键词>     按名称递归搜索
        tree [深度]       目录树，默认 3 层
        du [目录]         统计占用空间
        help             这份说明
        """
    }

    private func tokenize(_ line: String) -> [String] {
        var tokens: [String] = []
        var current = ""
        var inQuote = false
        for char in line {
            if char == "\"" {
                inQuote.toggle()
                continue
            }
            if char == " " && !inQuote {
                if !current.isEmpty {
                    tokens.append(current)
                    current = ""
                }
                continue
            }
            current.append(char)
        }
        if !current.isEmpty { tokens.append(current) }
        return tokens
    }

    private func echoContent(_ raw: String) -> String {
        var text = raw
        if text.hasPrefix("echo ") {
            text = String(text.dropFirst(5))
        }
        if text.hasPrefix("\"") && text.hasSuffix("\"") && text.count >= 2 {
            text = String(text.dropFirst().dropLast())
        }
        return text
    }

    private func writeFile(raw: String, content: String) -> CommandResult {
        guard let url = resolve(raw) else { return fail("路径不在工作区内") }
        do {
            try content.write(to: url, atomically: true, encoding: .utf8)
            return CommandResult(ok: true, text: "已写入 \(raw)（\(content.count) 字符）")
        } catch {
            return fail("写入失败：\(error.localizedDescription)")
        }
    }

    private func resolve(_ raw: String) -> URL? {
        let candidate: URL
        if raw.hasPrefix("/") {
            candidate = root.appendingPathComponent(String(raw.dropFirst()))
        } else {
            candidate = cwd.appendingPathComponent(raw)
        }
        let normalized = candidate.standardizedFileURL
        let rootPath = root.standardizedFileURL.path
        let path = normalized.path
        guard path == rootPath || path.hasPrefix(rootPath + "/") else { return nil }
        return normalized
    }

    private func relativePath(_ url: URL) -> String {
        let rootPath = root.path
        let path = url.standardizedFileURL.path
        if path == rootPath { return "" }
        if path.hasPrefix(rootPath + "/") {
            return String(path.dropFirst(rootPath.count + 1))
        }
        return path
    }

    private func displayName(_ url: URL) -> String {
        let isDirectory = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
        return url.lastPathComponent + (isDirectory ? "/" : "")
    }

    private func fail(_ message: String) -> CommandResult {
        CommandResult(ok: false, text: message)
    }
}
