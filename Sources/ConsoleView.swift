import SwiftUI

struct ConsoleLine: Identifiable {
    enum Kind {
        case input
        case output
        case error
    }

    let id = UUID()
    let kind: Kind
    let text: String
}

final class ConsoleStore: ObservableObject {
    @Published var lines: [ConsoleLine] = []
    @Published var input: String = ""

    private let engine: CommandEngine

    init() {
        engine = CommandEngine(root: FileStore.documentsURL())
        lines = [
            ConsoleLine(kind: .output, text: "DSH Pocket · 本机文件控制台"),
            ConsoleLine(kind: .output, text: "工作区：\(FileStore.documentsURL().path)"),
            ConsoleLine(kind: .output, text: "输入 help 查看命令")
        ]
    }

    func submit() {
        let command = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !command.isEmpty else { return }
        input = ""
        lines.append(ConsoleLine(kind: .input, text: engine.prompt + " $ " + command))
        let result = engine.run(command)
        if !result.text.isEmpty {
            lines.append(ConsoleLine(kind: result.ok ? .output : .error, text: result.text))
        }
    }

    func preset(_ command: String) {
        input = command
        submit()
    }

    func clear() {
        lines.removeAll()
    }
}

struct ConsoleView: View {
    @StateObject private var console = ConsoleStore()

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 8) {
                            ForEach(console.lines) { line in
                                Text(line.text)
                                    .font(.system(size: 13, design: .monospaced))
                                    .foregroundStyle(color(for: line.kind))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .textSelection(.enabled)
                                    .id(line.id)
                            }
                        }
                        .padding(14)
                    }
                    .onChange(of: console.lines.count) { _ in
                        if let last = console.lines.last {
                            withAnimation(.easeOut(duration: 0.15)) {
                                proxy.scrollTo(last.id, anchor: .bottom)
                            }
                        }
                    }
                }

                Divider()

                HStack(spacing: 8) {
                    TextField("输入命令，例如 ls -l", text: $console.input)
                        .font(.system(size: 13, design: .monospaced))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.go)
                        .onSubmit { console.submit() }
                    Button("运行") { console.submit() }
                        .buttonStyle(.borderedProminent)
                        .disabled(console.input.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                .padding(10)
                .background(.bar)
            }
            .navigationTitle("控制台")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("ls -l") { console.preset("ls -l") }
                        Button("tree") { console.preset("tree") }
                        Button("du") { console.preset("du") }
                        Button("help") { console.preset("help") }
                        Divider()
                        Button("清空记录") { console.clear() }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
        }
    }

    private func color(for kind: ConsoleLine.Kind) -> Color {
        switch kind {
        case .input: return .accentColor
        case .output: return .primary
        case .error: return .red
        }
    }
}
