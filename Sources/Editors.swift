import SwiftUI
import UIKit

// MARK: - 文本编辑

struct TextFileView: View {
    let url: URL

    @State private var text: String = ""
    @State private var original: String = ""
    @State private var loadFailed = false
    @State private var message: String?

    var body: some View {
        Group {
            if loadFailed {
                VStack(spacing: 14) {
                    Image(systemName: "doc.questionmark")
                        .font(.system(size: 42, weight: .light))
                        .foregroundStyle(.secondary)
                    Text("这个文件不是文本格式，编辑器打不开")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    ShareLink(item: url) {
                        Label("导出/分享", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(.bordered)
                }
                .padding()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                TextEditor(text: $text)
                    .font(.system(.body, design: .monospaced))
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .padding(8)
            }
        }
        .navigationTitle(url.lastPathComponent)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("保存") { save() }
                    .disabled(loadFailed || text == original)
            }
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: url) {
                    Image(systemName: "square.and.arrow.up")
                }
            }
        }
        .onAppear { load() }
        .alert("提示", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("好") { message = nil }
        } message: {
            Text(message ?? "")
        }
    }

    private func load() {
        guard original.isEmpty, !loadFailed else { return }
        if let content = try? String(contentsOf: url, encoding: .utf8) {
            text = content
            original = content
        } else if let content = try? String(contentsOf: url, encoding: .isoLatin1) {
            text = content
            original = content
        } else {
            loadFailed = true
        }
    }

    private func save() {
        do {
            try text.write(to: url, atomically: true, encoding: .utf8)
            original = text
            message = "已保存"
        } catch {
            message = "保存失败：" + error.localizedDescription
        }
    }
}

// MARK: - 图片预览

struct ImageViewerView: View {
    let url: URL

    @State private var image: UIImage?
    @State private var failed = false

    var body: some View {
        Group {
            if let image = image {
                ScrollView([.horizontal, .vertical]) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .padding(8)
                }
            } else if failed {
                VStack(spacing: 14) {
                    Image(systemName: "photo.badge.exclamationmark")
                        .font(.system(size: 42, weight: .light))
                        .foregroundStyle(.secondary)
                    Text("无法预览这张图片")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    ShareLink(item: url) {
                        Label("导出/分享", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(.bordered)
                }
                .padding()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .navigationTitle(url.lastPathComponent)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: url) {
                    Image(systemName: "square.and.arrow.up")
                }
            }
        }
        .onAppear(perform: load)
    }

    private func load() {
        guard image == nil, !failed else { return }
        if let data = try? Data(contentsOf: url), let loaded = UIImage(data: data) {
            image = loaded
        } else {
            failed = true
        }
    }
}
