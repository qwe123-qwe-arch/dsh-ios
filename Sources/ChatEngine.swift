import Foundation
import Combine
import Security

// MARK: - 消息

struct ChatMessage: Identifiable, Codable, Hashable {
    enum Role: String, Codable {
        case system
        case user
        case assistant
    }

    var id = UUID()
    var role: Role
    var content: String
}

// MARK: - 配置

enum APIConfig {
    private static let baseKey = "dsh.chat.baseURL"
    private static let modelKey = "dsh.chat.model"
    private static let maxTokensKey = "dsh.chat.maxTokens"

    static var baseURL: String {
        get { UserDefaults.standard.string(forKey: baseKey) ?? "https://api.deepseek.com/v1" }
        set { UserDefaults.standard.set(newValue, forKey: baseKey) }
    }

    static var model: String {
        get { UserDefaults.standard.string(forKey: modelKey) ?? "deepseek-chat" }
        set { UserDefaults.standard.set(newValue, forKey: modelKey) }
    }

    static var maxTokens: Int {
        get {
            let value = UserDefaults.standard.integer(forKey: maxTokensKey)
            return value > 0 ? value : 2048
        }
        set { UserDefaults.standard.set(newValue, forKey: maxTokensKey) }
    }

    static var apiKey: String {
        get { Keychain.read("dsh.apiKey") ?? "" }
        set { Keychain.write("dsh.apiKey", newValue) }
    }

    static var isConfigured: Bool { !apiKey.isEmpty }
}

// MARK: - 钥匙串

enum Keychain {
    private static let service = "com.dsh.pocket"

    static func read(_ account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data,
              let text = String(data: data, encoding: .utf8) else {
            return nil
        }
        return text
    }

    @discardableResult
    static func write(_ account: String, _ value: String) -> Bool {
        let base: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(base as CFDictionary)
        guard !value.isEmpty else { return true }
        var add = base
        add[kSecValueData as String] = Data(value.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        return SecItemAdd(add as CFDictionary, nil) == errSecSuccess
    }

    static func delete(_ account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}

// MARK: - 错误

enum ChatError: LocalizedError {
    case badURL
    case badResponse
    case http(Int, String)

    var errorDescription: String? {
        switch self {
        case .badURL:
            return "接口地址不合法，检查设置里的 Base URL"
        case .badResponse:
            return "服务器没有返回有效响应"
        case .http(let code, let detail):
            let extra = detail.trimmingCharacters(in: .whitespacesAndNewlines)
            return "HTTP \(code)：" + (extra.isEmpty ? "请求被拒绝，检查 Key 和模型名" : String(extra.prefix(240)))
        }
    }
}

// MARK: - 对话引擎

@MainActor
final class ChatEngine: ObservableObject {
    @Published var messages: [ChatMessage] = []
    @Published var input: String = ""
    @Published var isStreaming: Bool = false
    @Published var errorMessage: String?

    private var task: Task<Void, Never>?

    func cancel() {
        task?.cancel()
        task = nil
        isStreaming = false
    }

    func clear() {
        cancel()
        messages.removeAll()
        errorMessage = nil
    }

    func send() {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isStreaming else { return }
        guard APIConfig.isConfigured else {
            errorMessage = "还没填 API Key，点右上角的设置"
            return
        }

        input = ""
        errorMessage = nil
        messages.append(ChatMessage(role: .user, content: text))

        let replyID = UUID()
        messages.append(ChatMessage(id: replyID, role: .assistant, content: ""))

        let history: [[String: String]] = messages
            .filter { $0.id != replyID }
            .map { ["role": $0.role.rawValue, "content": $0.content] }

        isStreaming = true
        task = Task { [weak self] in
            guard let self = self else { return }
            do {
                try await self.stream(history: history, replyID: replyID)
            } catch is CancellationError {
                // 用户主动停止，已收到的内容保留
            } catch {
                if !Task.isCancelled {
                    self.errorMessage = error.localizedDescription
                }
            }
            self.isStreaming = false
        }
    }

    private func stream(history: [[String: String]], replyID: UUID) async throws {
        let trimmed = APIConfig.baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let base = trimmed.hasSuffix("/") ? String(trimmed.dropLast()) : trimmed
        guard let url = URL(string: base + "/chat/completions") else {
            throw ChatError.badURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 180
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer " + APIConfig.apiKey, forHTTPHeaderField: "Authorization")

        var payload: [[String: String]] = []
        payload.append([
            "role": "system",
            "content": "你是 DSH Pocket 里的助手。回答先给结论，能直接给命令就给命令，少铺垫。用户手机上有文件浏览和控制台，需要时可以让他去那边操作。"
        ])
        payload.append(contentsOf: history)

        let body: [String: Any] = [
            "model": APIConfig.model,
            "messages": payload,
            "stream": true,
            "temperature": 0.7,
            "max_tokens": APIConfig.maxTokens
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body, options: [])

        let (bytes, response) = try await URLSession.shared.bytes(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw ChatError.badResponse
        }
        guard http.statusCode == 200 else {
            var detail = ""
            for try await line in bytes.lines {
                detail += line
            }
            throw ChatError.http(http.statusCode, detail)
        }

        var raw = ""
        var received = false

        for try await line in bytes.lines {
            if Task.isCancelled { return }
            guard line.hasPrefix("data:") else {
                raw += line
                continue
            }
            let chunk = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
            if chunk == "[DONE]" { break }
            guard let data = chunk.data(using: .utf8) else { continue }
            if let piece = ChatEngine.delta(from: data) {
                received = true
                append(piece, to: replyID)
            }
        }

        if !received, let data = raw.data(using: .utf8), let text = ChatEngine.fullText(from: data) {
            append(text, to: replyID)
        }
    }

    private func append(_ piece: String, to id: UUID) {
        guard let index = messages.firstIndex(where: { $0.id == id }) else { return }
        messages[index].content += piece
    }

    private static func delta(from data: Data) -> String? {
        guard let object = try? JSONSerialization.jsonObject(with: data),
              let dict = object as? [String: Any],
              let choices = dict["choices"] as? [[String: Any]],
              let first = choices.first else {
            return nil
        }
        if let delta = first["delta"] as? [String: Any],
           let content = delta["content"] as? String {
            return content
        }
        if let message = first["message"] as? [String: Any],
           let content = message["content"] as? String {
            return content
        }
        return nil
    }

    private static func fullText(from data: Data) -> String? {
        guard let object = try? JSONSerialization.jsonObject(with: data),
              let dict = object as? [String: Any],
              let choices = dict["choices"] as? [[String: Any]],
              let first = choices.first else {
            return nil
        }
        if let message = first["message"] as? [String: Any],
           let content = message["content"] as? String {
            return content
        }
        if let text = first["text"] as? String {
            return text
        }
        return nil
    }
}