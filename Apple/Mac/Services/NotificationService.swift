import AppKit
import Foundation
import OSLog
import UserNotifications

/// Injection point for price alerts; tests inject a recording double instead of sending real notifications.
@MainActor
protocol PriceAlertNotifying {
    func sendPriceAlert(
        coin: Coin,
        alertKind: CoinAlertKind,
        threshold: Double,
        changePercent: Double,
        baseCurrency: BaseCurrency,
        usdToTargetRate: Double
    )
}

/// Text and direction of one price alert, shared by the system notification and the notch alert.
struct PriceAlertMessage: Equatable {
    enum Direction: Equatable { case up, down }

    let coinID: String
    let symbol: String
    let name: String
    let logoAssetName: String?
    let logoURL: String?
    /// System notification text; the notch alert shows the sentence under its first line.
    let title: String
    let subtitle: String
    /// Notch alert: the current price in the display currency, with its currency symbol.
    let priceText: String
    /// Notch alert: the move that fired a Change alert, or the coin's price change for Above / Below; nil when unknown.
    let changeText: String?
    let direction: Direction?

    @MainActor
    init(
        coin: Coin,
        alertKind: CoinAlertKind,
        threshold: Double,
        changePercent: Double,
        baseCurrency: BaseCurrency,
        usdToTargetRate: Double
    ) {
        coinID = coin.id
        symbol = coin.symbol
        name = coin.name
        logoAssetName = coin.logoAssetName
        logoURL = coin.logoURL
        title = String(format: loc("notification.priceAlert.title"), coin.name)
        priceText = coin.currentPrice.map { PriceFormatter.format($0, currency: baseCurrency) } ?? "--"

        // The sentence uses the short price without a currency symbol, as before the notch alert existed.
        let sentencePrice = coin.currentPrice.map { PriceFormatter.formatShort($0) } ?? "--"
        let change: Double?
        switch alertKind {
        case .notSet:
            subtitle = String(format: loc("notification.priceAlert.notSet"), coin.symbol, sentencePrice)
            change = coin.priceChangePercent
        case .change:
            let direction = changePercent >= 0 ? loc("notification.direction.up") : loc("notification.direction.down")
            let formattedChange = String(format: "%.2f%%", abs(changePercent))
            subtitle = String(format: loc("notification.priceAlert.change"), coin.symbol, direction, formattedChange, sentencePrice)
            change = changePercent
        case .above, .below:
            let thresholdDisplay = PriceFormatter.alertDisplayAmount(fromUsd: threshold, usdToTargetRate: usdToTargetRate)
            let thresholdText = PriceFormatter.format(thresholdDisplay, currency: baseCurrency)
            let key = alertKind == .above ? "notification.priceAlert.above" : "notification.priceAlert.below"
            subtitle = String(format: loc(key), coin.symbol, thresholdText, sentencePrice)
            change = coin.priceChangePercent
        }
        changeText = change.map(PriceFormatter.formatPercent)
        direction = change.map { $0 >= 0 ? .up : .down }
    }
}

/// Sends each alert to the presenter chosen by "Alert Style"; the setting is read per alert, so a change applies at once.
@MainActor
final class PriceAlertDispatcher: PriceAlertNotifying {
    private let style: () -> AlertStyle
    private let notification: PriceAlertNotifying
    private let notch: PriceAlertNotifying

    init(style: @escaping () -> AlertStyle, notification: PriceAlertNotifying, notch: PriceAlertNotifying) {
        self.style = style
        self.notification = notification
        self.notch = notch
    }

    func sendPriceAlert(
        coin: Coin,
        alertKind: CoinAlertKind,
        threshold: Double,
        changePercent: Double,
        baseCurrency: BaseCurrency,
        usdToTargetRate: Double
    ) {
        let presenter = style() == .notch ? notch : notification
        presenter.sendPriceAlert(
            coin: coin, alertKind: alertKind, threshold: threshold, changePercent: changePercent,
            baseCurrency: baseCurrency, usdToTargetRate: usdToTargetRate
        )
    }
}

@MainActor
final class NotificationService: NSObject, PriceAlertNotifying, UNUserNotificationCenterDelegate {
    static let shared = NotificationService()
    private nonisolated static let logger = Logger(subsystem: "com.gicek.coinscal", category: "Notifications")

    /// Makes alerts show as banners while Coinscal is frontmost too (for example with Settings open); without a
    /// delegate, macOS only files them in Notification Center then. Called once at launch, never in the test host.
    func activate() {
        UNUserNotificationCenter.current().delegate = self
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, error in
            if let error {
                Self.logger.error("Notification permission error: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    /// True when the user has turned off Coinscal's notifications in System Settings.
    func isAuthorizationDenied() async -> Bool {
        let status = await withCheckedContinuation { (continuation: CheckedContinuation<UNAuthorizationStatus, Never>) in
            UNUserNotificationCenter.current().getNotificationSettings { settings in
                continuation.resume(returning: settings.authorizationStatus)
            }
        }
        return status == .denied
    }

    /// Opens Coinscal's page in System Settings → Notifications.
    func openSystemNotificationSettings() {
        let id = Bundle.main.bundleIdentifier ?? ""
        guard let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(id)") else { return }
        NSWorkspace.shared.open(url)
    }

    func sendPriceAlert(
        coin: Coin,
        alertKind: CoinAlertKind,
        threshold: Double,
        changePercent: Double,
        baseCurrency: BaseCurrency,
        usdToTargetRate: Double
    ) {
        let message = PriceAlertMessage(
            coin: coin, alertKind: alertKind, threshold: threshold, changePercent: changePercent,
            baseCurrency: baseCurrency, usdToTargetRate: usdToTargetRate
        )
        let content = UNMutableNotificationContent()
        content.title = message.title
        content.subtitle = message.subtitle
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: "price-alert-\(coin.id)-\(Date().timeIntervalSince1970)",
            content: content,
            trigger: nil
        )

        UNUserNotificationCenter.current().add(request) { error in
            if let error {
                Self.logger.error("Failed to deliver notification: \(error.localizedDescription, privacy: .public)")
            }
        }
    }
}
