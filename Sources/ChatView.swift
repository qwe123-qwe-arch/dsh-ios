import SwiftUI

// MARK: - 对话页

struct ChatView: View {
    @StateObject private var engine = ChatEngine()
    @State private var showingSettings = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                messageList
                inputBar
            }
            .navigationTitle("对话")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        engine.clear()
                    } label: {
                        Image(systemName: "trash")
                    }
                    .disabled(engine.messages.isEmpty)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showingSettings = true
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                    }
                }
            }
            .sheet(isPresented: $showingSettings) {
                APISettingsView()
            }
        }
    }

    private var messageList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    if engine.messages.isEmpty {
                        emptyState
                    }
                    ForEach(engine.messages) { message in
                        bubble(message)
                            .id(message.id)
                    }
                    if let error = engine.errorMessage {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .padding(.horizontal, 16)
                    }
                }
                .padding(.vertical, 12)
            }
            .onChange(of: engine.messages.count) { _ in
                scrollToBottom(proxy)
            }
            .onChange(of: engine.messages.last?.content) { _ in
                scrollToBottom(proxy)
            }
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "sparkles")
                    .font(.title2)
                    .foregroundStyle(.indigo)
                Text("接个模型就能聊")
                    .font(.headline)
            }
            Text("填好 Base URL、模型名和 API Key，这里是真跑推理，不是本地规则回复。任何 OpenAI 兼容接口都能用。")
                .font(.footnote)
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 8) {
                promptChip("这台手机现在能访问哪些目录？")
                promptChip("给我一条清理 App 缓存的命令思路")
                promptChip("解释一下 iOS 沙盒是什么")
            }

            Button {
                showingSettings = true
            } label: {
                Label("去填接口配置", systemImage: "key")
                    .font(.footnote.bold())
            }
            .buttonStyle(.borderedProminent)
            .tint(.indigo)
        }
        .padding(.horizontal, 16)
        .padding(.top, 24)
    }

    private func promptChip(_ text: String) -> some View {
        Button {
            engine.input = text
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "arrow.up.right")
                    .font(.caption2)
                Text(text)
                    .font(.footnote)
                    .multilineTextAlignment(.leading)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color(.secondarySystemBackground))
            )
        }
        .buttonStyle(.plain)
    }

    private func bubble(_ message: ChatMessage) -> some View {
        HStack(alignment: .top) {
            if message.role == .user {
                Spacer(minLength: 48)
            }
            VStack(alignment: .leading, spacing: 4) {
                if message.role == .assistant && message.content.isEmpty {
                    HStack(spacing: 6) {
                        ProgressView()
                            .scaleEffect(0.8)
                        Text("思考中…")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                } else {
                    Text(message.content)
                        .font(.system(size: 15))
                        .textSelection(.enabled)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(message.role == .user ? Color.indigo.opacity(0.16) : Color(.secondarySystemBackground))
            )
            if message.role != .user {
                Spacer(minLength: 48)
            }
        }
        .padding(.horizontal, 12)
    }

    private var inputBar: some View {
        HStack(alignment: .bottom, spacing: 8) {
            TextField("说点什么…", text: $engine.input, axis: .vertical)
                .lineLimit(1...5)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color(.secondarySystemBackground))
                )

            if engine.isStreaming {
                Button {
                    engine.cancel()
                } label: {
                    Image(systemName: "stop.circle.fill")
                        .font(.system(size: 30))
                        .foregroundStyle(.red)
                }
            } else {
                Button {
                    engine.send()
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 30))
                        .foregroundStyle(.indigo)
                }
                .disabled(engine.input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.bar)
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy) {
        guard let last = engine.messages.last else { return }
        withAnimation(.easeOut(duration: 0.15)) {
            proxy.scrollTo(last.id, anchor: .bottom)
        }
    }
}

// MARK: - 接口设置

struct APISettingsView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var baseURL = APIConfig.baseURL
    @State private var model = APIConfig.model
    @State private var apiKey = APIConfig.apiKey
    @State private var maxTokens = String(APIConfig.maxTokens)

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Base URL", text: $baseURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                    TextField("模型名", text: $model)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("API Key", text: $apiKey)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("接口")
                } footer: {
                    Text("任何 OpenAI 兼容接口都能用。DeepSeek 填 https://api.deepseek.com/v1 + deepseek-chat；火山方舟填 https://ark.cn-beijing.volces.com/api/v3 + 你的推理接入点 ID。Key 存在系统钥匙串。")
                }

                Section {
                    HStack {
                        Text("最大输出")
                        Spacer()
                        TextField("2048", text: $maxTokens)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                    }
                } footer: {
                    Text("单位是 token。太小会把答案截断，2048 够日常用。")
                }

                Section {
                    Button {
                        save()
                    } label: {
                        Text("保存并返回")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.indigo)
                }
            }
            .navigationTitle("对话设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }

    private func save() {
        APIConfig.baseURL = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        APIConfig.model = model.trimmingCharacters(in: .whitespacesAndNewlines)
        APIConfig.apiKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if let value = Int(maxTokens), value > 0 {
            APIConfig.maxTokens = value
        }
        dismiss()
    }
}