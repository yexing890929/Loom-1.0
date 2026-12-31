import AppKit
import SwiftUI

struct MailFeedback {
    let recipient = "fywdream@gmail.com"
    let subject = "Loom 使用反馈"
    let body: String

    static var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.1"
    }

    init(appVersion: String, systemVersion: OperatingSystemVersion) {
        body = """
        你好，我想反馈一下 Loom 的使用体验。

        描述： 【问题或建议】



        期望： 【想要的效果】



        ---------------------------------------------------------
        Loom 版本： \(appVersion)
        macOS 版本： \(systemVersion.majorVersion).\(systemVersion.minorVersion).\(systemVersion.patchVersion)
        """
    }

    var draftURL: URL? {
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = recipient
        components.queryItems = [
            URLQueryItem(name: "subject", value: subject),
            URLQueryItem(name: "body", value: body.replacingOccurrences(of: "\n", with: "\r\n"))
        ]
        return components.url
    }

    var clipboardText: String {
        "收件人：\(recipient)\n主题：\(subject)\n\n\(body)"
    }

    @MainActor
    func openDraft() async -> Bool {
        let workspace = NSWorkspace.shared
        guard let url = draftURL, let client = workspace.urlForApplication(toOpen: url) else {
            return false
        }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.promptsUserIfNeeded = false
        do {
            _ = try await workspace.open([url], withApplicationAt: client, configuration: configuration)
            return true
        } catch {
            return false
        }
    }

    @MainActor
    func offerClipboardCopy(to pasteboard: NSPasteboard = .general) {
        while true {
            pasteboard.clearContents()
            let copied = pasteboard.setString(clipboardText, forType: .string)
            let alert = NSAlert()
            if copied {
                alert.messageText = "已复制反馈邮箱及反馈模板"
                alert.informativeText = "未检测到邮件客户端，已复制反馈邮箱及反馈模板至剪贴板，你可在网页邮箱中发送。"
                alert.addButton(withTitle: "我知道了")
            } else {
                alert.messageText = "未能复制反馈邮箱及反馈模板"
                alert.informativeText = "无法打开邮件客户端，且未能将反馈内容写入剪贴板。"
                alert.addButton(withTitle: "重试复制")
                alert.addButton(withTitle: "取消").keyEquivalent = "\u{1b}"
            }
            let response = alert.runModal()
            if copied || response != .alertFirstButtonReturn { return }
        }
    }
}

struct MailFeedbackRow: View {
    @State private var isOpeningDraft = false

    var body: some View {
        Button {
            isOpeningDraft = true
            Task { @MainActor in
                defer { isOpeningDraft = false }
                let feedback = MailFeedback(appVersion: MailFeedback.appVersion,
                                            systemVersion: ProcessInfo.processInfo.operatingSystemVersion)
                if !(await feedback.openDraft()) { feedback.offerClipboardCopy() }
            }
        } label: {
            HStack(spacing: 12) {
                Text("邮件反馈").font(.custom("PingFangSC-Regular", fixedSize: NSFont.systemFontSize))
                Spacer(minLength: 12)
                Image(systemName: "chevron.forward")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: 24)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isOpeningDraft)
        .listRowInsets(EdgeInsets(top: 8, leading: 10, bottom: 8, trailing: 10))
    }
}
