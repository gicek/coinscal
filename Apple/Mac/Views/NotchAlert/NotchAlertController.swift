import AppKit
import Combine
import SwiftUI

/// Alerts waiting to be shown. A newer alert for a coin replaces its waiting one; beyond the limit the oldest go.
struct NotchAlertQueue {
    static let limit = 5
    private(set) var items: [PriceAlertMessage] = []

    var isEmpty: Bool { items.isEmpty }

    mutating func enqueue(_ message: PriceAlertMessage) {
        items.removeAll { $0.coinID == message.coinID }
        items.append(message)
        if items.count > Self.limit { items.removeFirst(items.count - Self.limit) }
    }

    mutating func dequeue() -> PriceAlertMessage? {
        items.isEmpty ? nil : items.removeFirst()
    }

    mutating func removeAll() { items.removeAll() }
}

/// Borderless, non-activating window above the menu bar. Its transparent pixels pass clicks through, so only the
/// island itself takes the pointer.
final class NotchAlertWindow: NSPanel {
    init(frame: CGRect) {
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        // Above the menu bar and the system's own menu bar overlay, below pop-up menus and alerts.
        level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        hidesOnDeactivate = false
        isMovable = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        setFrame(frame, display: false)
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Takes the click that opens the panel even though Coinscal isn't active.
private final class NotchAlertHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// Notch alert (docs/ARCHITECTURE.md, "Notch Alerts"): a Dynamic Island–style banner that grows out of the screen's
/// cutout, or drops in from the top edge on a screen without one, then shrinks back.
@MainActor
final class NotchAlertController: PriceAlertNotifying {
    static let displayDuration: Duration = .seconds(5)
    /// Time the island stays after the pointer leaves it.
    static let lingerAfterHover: Duration = .milliseconds(1500)

    private enum Phase { case idle, shown, collapsing }

    private let model = NotchAlertModel()
    private let settingsVM: SettingsViewModel
    private let logoStore: CoinLogoStore?
    private let onActivate: () -> Void
    private var queue = NotchAlertQueue()
    private var windows: [NotchAlertWindow] = []
    private var phase = Phase.idle
    private var isHovering = false
    private var dismissTask: Task<Void, Never>?
    private var collapseTask: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()
    /// Kept while it plays; NSSound stops when released.
    private var sound: NSSound?

    init(settingsVM: SettingsViewModel, logoStore: CoinLogoStore?, onActivate: @escaping () -> Void) {
        self.settingsVM = settingsVM
        self.logoStore = logoStore
        self.onActivate = onActivate
        model.onHoverChange = { [weak self] in self?.hoverChanged($0) }
        model.onClick = { [weak self] in self?.clicked() }

        // Displays added, removed, or rearranged: rebuild the windows in place, without animating.
        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.rebuildWindows() }
            .store(in: &cancellables)
    }

    func sendPriceAlert(
        coin: Coin,
        alertKind: CoinAlertKind,
        threshold: Double,
        changePercent: Double,
        baseCurrency: BaseCurrency,
        usdToTargetRate: Double
    ) {
        present(PriceAlertMessage(
            coin: coin, alertKind: alertKind, threshold: threshold, changePercent: changePercent,
            baseCurrency: baseCurrency, usdToTargetRate: usdToTargetRate
        ))
    }

    func present(_ message: PriceAlertMessage) {
        queue.enqueue(message)
        if phase == .idle { showNext() }
        // While shown, the dismiss timer moves on to the queue; while collapsing, the collapse does.
    }

    // MARK: - Showing

    private func showNext() {
        // While collapsing, the alert waits; `finishCollapse` shows it.
        guard phase != .collapsing, let message = queue.dequeue() else { return }
        updateColors()
        if phase == .idle {
            model.isExpanded = false
            model.message = message
            model.messageID += 1
            openWindows()
            guard !windows.isEmpty else {
                queue.removeAll()
                return
            }
            phase = .shown
            // Let the windows draw the collapsed island first, so the spring starts from the cutout.
            DispatchQueue.main.async { [weak self] in
                withAnimation(NotchAlertMotion.expand) { self?.model.isExpanded = true }
            }
        } else {
            withAnimation(NotchAlertMotion.swap) {
                model.message = message
                model.messageID += 1
            }
        }
        announce(message)
        if settingsVM.settings.notchAlertSound { playSound() }
        scheduleDismiss(after: Self.displayDuration)
    }

    private func scheduleDismiss(after delay: Duration) {
        dismissTask?.cancel()
        dismissTask = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            self?.dismissTimerFired()
        }
    }

    private func dismissTimerFired() {
        guard phase == .shown, !isHovering else { return }  // leaving the island reschedules
        if queue.isEmpty {
            collapse()
        } else {
            showNext()
        }
    }

    /// Only an open island tracks the pointer, so a hover during the collapse can't keep the next alert open.
    private func hoverChanged(_ hovering: Bool) {
        guard phase == .shown, isHovering != hovering else { return }
        isHovering = hovering
        if hovering {
            dismissTask?.cancel()
        } else {
            scheduleDismiss(after: Self.lingerAfterHover)
        }
    }

    private func clicked() {
        guard phase == .shown else { return }
        queue.removeAll()
        collapse()
        onActivate()
    }

    private func collapse() {
        dismissTask?.cancel()
        phase = .collapsing
        isHovering = false
        withAnimation(NotchAlertMotion.collapse) { model.isExpanded = false }
        collapseTask?.cancel()
        collapseTask = Task { [weak self] in
            try? await Task.sleep(for: NotchAlertMotion.collapseSettle)
            guard !Task.isCancelled else { return }
            self?.finishCollapse()
        }
    }

    /// The island is back in the cutout (or above the edge); fade out what may differ from the real cutout and remove.
    private func finishCollapse() {
        let closing = windows
        windows = []
        model.message = nil
        phase = .idle
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.12
            closing.forEach { $0.animator().alphaValue = 0 }
        } completionHandler: {
            MainActor.assumeIsolated { closing.forEach { $0.orderOut(nil) } }
        }
        if !queue.isEmpty { showNext() }
    }

    // MARK: - Windows

    private func targetScreens() -> [NSScreen] {
        let screens = NSScreen.screens
        switch settingsVM.settings.notchAlertDisplays {
        case .all:
            return screens
        case .main:
            return Array(screens.prefix(1))
        case .active:
            let pointer = NSEvent.mouseLocation
            return [screens.first { NSMouseInRect(pointer, $0.frame, false) } ?? screens.first].compactMap { $0 }
        }
    }

    private func openWindows() {
        windows = targetScreens().map(makeWindow)
        windows.forEach { $0.orderFrontRegardless() }
    }

    private func makeWindow(for screen: NSScreen) -> NotchAlertWindow {
        let geometry = NotchAlertGeometry(metrics: NotchAlertScreenMetrics(screen: screen))
        let window = NotchAlertWindow(frame: geometry.windowFrame)
        let root = NotchAlertView(model: model, geometry: geometry)
            .environment(\.coinLogoStore, logoStore)
        window.contentView = NotchAlertHostingView(rootView: root)
        return window
    }

    /// The new windows report the pointer afresh, so the hover state restarts with a short linger.
    private func rebuildWindows() {
        guard phase == .shown else { return }
        windows.forEach { $0.orderOut(nil) }
        openWindows()
        isHovering = false
        scheduleDismiss(after: Self.lingerAfterHover)
    }

    // MARK: - Helpers

    /// The file macOS 27 plays for app notifications by default ("texttone:Rebound" in ToneLibrary). There is no
    /// public API for the user's notification sound, so a changed choice isn't followed; where the file is missing
    /// (older macOS), the system alert sound plays instead.
    static let notificationSoundURL = URL(
        fileURLWithPath: "/System/Library/PrivateFrameworks/ToneLibrary.framework/Resources/AlertTones/EncoreInfinitum/Rebound-EncoreInfinitum.caf"
    )

    private func playSound() {
        sound?.stop()
        guard let tone = NSSound(contentsOf: Self.notificationSoundURL, byReference: true) else {
            sound = nil
            NSSound.beep()
            return
        }
        sound = tone
        tone.play()
    }

    private func updateColors() {
        let settings = settingsVM.settings
        model.upColor = settings.priceColorEnabled ? settingsVM.upColor(for: settings.colorScheme) : .white
        model.downColor = settings.priceColorEnabled ? settingsVM.downColor(for: settings.colorScheme) : .white
    }

    /// VoiceOver reads the alert, since the island never takes focus.
    private func announce(_ message: PriceAlertMessage) {
        NSAccessibility.post(
            element: NSApp as Any,
            notification: .announcementRequested,
            userInfo: [
                .announcement: "\(message.title). \(message.subtitle)",
                .priority: NSAccessibilityPriorityLevel.high.rawValue,
            ]
        )
    }
}
