import AppKit
import ImageIO
import SwiftUI

enum PermissionOnboardingPolicy {
    static let dismissedKey = "permissionOnboardingDismissedV1"
    static func shouldPresent(hasLaunched: Bool, dismissed: Bool, trusted: Bool) -> Bool {
        !dismissed && !hasLaunched
    }
}

final class PermissionOnboardingModel: ObservableObject {
    @Published private(set) var trusted: Bool
    private var check: Timer?
    private var activationObserver: NSObjectProtocol?
    private let onTrustChanged: (Bool) -> Void
    private let permission: () -> Bool
    private let openSettings: () -> Void
    private let onReturnWithoutPermission: () -> Void
    private let waitsForPermissionUntilClosed: Bool

    init(permission: @escaping () -> Bool = { WindowManager.trusted },
         openSettings: @escaping () -> Void = { WindowManager.openPermissionSettings() },
         waitsForPermissionUntilClosed: Bool = false,
         onReturnWithoutPermission: @escaping () -> Void = {},
         onTrustChanged: @escaping (Bool) -> Void) {
        self.permission = permission
        self.openSettings = openSettings
        self.onReturnWithoutPermission = onReturnWithoutPermission
        self.waitsForPermissionUntilClosed = waitsForPermissionUntilClosed
        trusted = permission()
        self.onTrustChanged = onTrustChanged
    }
    func start() {
        stop()
        refresh()
        activationObserver = NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            guard let self else { return }
            let wasAuthorizing = self.check != nil
            self.refresh()
            if wasAuthorizing, !self.trusted, !self.waitsForPermissionUntilClosed {
                self.check?.invalidate(); self.check = nil
                self.onReturnWithoutPermission()
            }
        }
    }
    func authorize() {
        refresh()
        guard !trusted else { return }
        openSettings()
        check?.invalidate()
        // A focus change can arrive before System Settings finishes granting access.
        // While the first-run guide is visible, let its check survive that change.
        check = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in self?.refresh() }
    }
    private func refresh() {
        trusted = permission()
        onTrustChanged(trusted)
        if trusted { check?.invalidate(); check = nil }
    }
    func stop() {
        check?.invalidate(); check = nil
        if let activationObserver { NotificationCenter.default.removeObserver(activationObserver) }
        activationObserver = nil
    }
    deinit { stop() }
}

struct PermissionOnboardingView: View {
    @ObservedObject var model: PermissionOnboardingModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showPostponeReminder = false
    var resources: URL? = PermissionOnboardingView.resourceDirectory
    let finish: () -> Void
    static let size = NSSize(width: 600, height: 432)
    private let primary = Color(red: 20 / 255, green: 21 / 255, blue: 22 / 255)
    private let secondary = Color(red: 105 / 255, green: 112 / 255, blue: 122 / 255)

    private static var resourceDirectory: URL? {
        #if SWIFT_PACKAGE
        Bundle.module.resourceURL?.appendingPathComponent("Onboarding")
        #else
        Bundle.main.resourceURL?.appendingPathComponent("Onboarding")
        #endif
    }

    var body: some View {
        ZStack {
            Color(red: 242 / 255, green: 242 / 255, blue: 247 / 255)
            VStack(spacing: 0) {
                // Shared identity: never replace or fade the Loom icon on a state change.
                ZStack(alignment: .topLeading) {
                    asset("AppIcon", fallbackSymbol: "macwindow")
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 100, height: 100)
                        .position(x: 300, y: 138)
                    if model.trusted {
                        asset("Success", fallbackSymbol: "checkmark.circle.fill")
                            .resizable()
                            .interpolation(.high)
                            .frame(width: 40.499, height: 40.499)
                            .position(x: 344, y: 186)
                            .transition(.opacity)
                    }
                }
                .frame(height: 224)
                .accessibilityHidden(true)
                ZStack {
                    page(trusted: model.trusted)
                        .id(model.trusted)
                        .transition(.opacity)
                }
                .frame(maxHeight: .infinity)
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.36), value: model.trusted)
        .alert("稍后可在设置中授权", isPresented: $showPostponeReminder) {
            Button("知道了") { finish() }
        } message: {
            Text("之后可点击菜单栏中的 Loom 图标 → 设置 → 权限 → 打开系统设置，在“辅助功能”中开启 Loom。")
        }
    }

    private func asset(_ name: String, fallbackSymbol: String) -> Image {
        if let baseURL = resources?.appendingPathComponent(name) {
            let pngURL = baseURL.appendingPathExtension("png")
            if let source = CGImageSourceCreateWithURL(pngURL as CFURL, nil),
               let image = CGImageSourceCreateImageAtIndex(source, 0, nil) {
                return Image(decorative: image, scale: 1)
            }
            // SwiftPM bundles the original app icon SVG; the app build rasterizes it.
            if let image = NSImage(contentsOf: baseURL.appendingPathExtension("svg")) {
                return Image(nsImage: image)
            }
        }
        return Image(systemName: fallbackSymbol)
    }

    private func page(trusted: Bool) -> some View {
        VStack(spacing: 0) {
            VStack(spacing: 8) {
                title(trusted: trusted)
                    .foregroundStyle(primary)
                    .frame(height: 26)
                    .accessibilityAddTraits(.isHeader)
                description(trusted: trusted)
                    .foregroundStyle(secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: 16)
            }
            .frame(width: 431)
            .frame(height: 100, alignment: .top)
            VStack(spacing: 20) {
                Button {
                    if trusted { finish() } else { model.authorize() }
                } label: {
                    Text(trusted ? "开始使用" : "前往授权")
                        .font(.custom("PingFangSC-Regular", fixedSize: 16))
                        .fontWeight(.regular)
                        .frame(width: 232, height: 48)
                }
                .buttonStyle(OnboardingPrimaryButtonStyle(fill: primary))
                .keyboardShortcut(.defaultAction)
                if !trusted {
                    Button("稍后设置") { showPostponeReminder = true }
                        .font(.custom("PingFangSC-Regular", fixedSize: 12))
                        .foregroundStyle(secondary)
                        .buttonStyle(.plain)
                        .frame(width: 232, height: 16)
                        .keyboardShortcut(.cancelAction)
                }
            }
            Spacer(minLength: 0)
        }
        .disabled(trusted != model.trusted)
        .accessibilityHidden(trusted != model.trusted)
    }

    private func title(trusted: Bool) -> Text {
        let chinese = Font.custom("PingFangSC-Semibold", fixedSize: 18)
        let latin = Font.system(size: 18, weight: .semibold)
        let loom = Text(verbatim: "Loom").font(latin)
        if trusted {
            return Text("\(Text(verbatim: "Good！").font(latin)) \(loom) \(Text("已准备就绪").font(chinese))")
        }
        return Text("\(Text("允许").font(chinese)) \(loom) \(Text("管理窗口").font(chinese))")
    }

    private func description(trusted: Bool) -> Text {
        let chinese = Font.custom("PingFangSC-Regular", fixedSize: 12)
        if trusted {
            return Text("你现在可以通过菜单栏图标或快捷键调整窗口，让我们开始吧！").font(chinese)
        }
        let loom = Text(verbatim: "Loom").font(.system(size: 12))
        let explanation = Text("需要辅助功能权限来移动窗口和调整大小，不读取窗口内容，请尽管放心～").font(chinese)
        return Text("\(loom) \(explanation)")
    }
}

private struct OnboardingPrimaryButtonStyle: ButtonStyle {
    let fill: Color

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .circular)
        return configuration.label
            .foregroundStyle(.white)
            .background(configuration.isPressed ? Color(white: 0.2) : fill, in: shape)
            .contentShape(shape)
    }
}

final class PermissionOnboardingController: NSWindowController, NSWindowDelegate {
    private let model: PermissionOnboardingModel
    private let onAuthorizationEnded: () -> Void
    init(onAuthorizationEnded: @escaping () -> Void = {}, onTrustChanged: @escaping (Bool) -> Void) {
        self.onAuthorizationEnded = onAuthorizationEnded
        model = PermissionOnboardingModel(waitsForPermissionUntilClosed: true, onTrustChanged: onTrustChanged)
        let window = NSWindow(contentRect: CGRect(origin: .zero, size: PermissionOnboardingView.size),
                              styleMask: [.titled, .closable, .fullSizeContentView],
                              backing: .buffered, defer: false)
        window.titlebarAppearsTransparent = true
        window.title = "Loom"
        window.identifier = NSUserInterfaceItemIdentifier("loom.permission-onboarding")
        window.isReleasedWhenClosed = false
        window.collectionBehavior.insert(.fullScreenNone)
        super.init(window: window)
        window.delegate = self
        let hostingView = NSHostingView(rootView: PermissionOnboardingView(model: model) { [weak self] in self?.close() })
        hostingView.safeAreaRegions = []
        window.contentView = hostingView
        window.center()
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
    func present() {
        model.start()
        NSApp.activate(ignoringOtherApps: true)
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
    }
    func windowWillClose(_ notification: Notification) {
        model.stop()
        onAuthorizationEnded()
        UserDefaults.standard.set(true, forKey: PermissionOnboardingPolicy.dismissedKey)
    }
}
