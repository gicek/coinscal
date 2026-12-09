import Foundation

struct AppSettings: Codable {
    /// Off by default: no login item is registered before the user opts in.
    var launchAtLogin: Bool = false
    var language: AppLanguage = .system
    var baseCurrency: BaseCurrency = .usd
    var priceChangeBasis: PriceChangeBasis = .rolling24h
    var priceColorEnabled: Bool = true
    var colorScheme: PriceColorScheme = .greenUpRedDown
    var customUpColorHex: String = Constants.Defaults.upColorHex
    var customDownColorHex: String = Constants.Defaults.downColorHex
    var priceChangeNotificationEnabled: Bool = true
    /// How price alerts are shown: a system notification, or an island at the top of the screen.
    var alertStyle: AlertStyle = .notification
    /// Which displays show the notch alert.
    var notchAlertDisplays: NotchAlertDisplays = .all
    /// Whether the notch alert plays the default notification sound; system notifications always play it.
    var notchAlertSound: Bool = false
    var pollingInterval: TimeInterval = Constants.Defaults.pollingInterval
    var showMenuBarBackground: Bool = true
    var menuBarContent: MenuBarContent = .price
    var showMenuBarCoinSymbol: Bool = true
    /// Desktop overlay (docs/ARCHITECTURE.md, "Desktop Ticker"): a click-through price panel on the desktop.
    var desktopOverlayEnabled: Bool = false
    /// Opacity of the frosted background (0...1); the text stays opaque.
    var desktopOverlayBackgroundOpacity: Double = 1
    /// Large adds 2pt to every text; icons keep their size.
    var desktopOverlayTextSize: DesktopOverlayTextSize = .normal
    /// Top-left corner of the window in global screen coordinates (any display); nil means the main display's
    /// default corner. The top stays put when the height follows the watchlist. Clamped onto the display it overlaps
    /// most when applied.
    var desktopOverlayTopLeft: DesktopOverlayOrigin? = nil
    var displayedCoinId: String = "bitcoin"
    var watchlistCoins: [WatchlistCoin] = [
        WatchlistCoin(coinId: "bitcoin", alertKind: .change, notificationThreshold: Constants.Defaults.defaultNotificationThreshold),
        WatchlistCoin(coinId: "ethereum", alertKind: .change, notificationThreshold: Constants.Defaults.defaultNotificationThreshold),
    ]

    enum CodingKeys: String, CodingKey {
        case launchAtLogin, language, baseCurrency, priceChangeBasis, priceColorEnabled, colorScheme
        case customUpColorHex, customDownColorHex
        case priceChangeNotificationEnabled, pollingInterval
        case alertStyle, notchAlertDisplays, notchAlertSound
        case showMenuBarBackground, menuBarContent, showMenuBarCoinSymbol, displayedCoinId
        case desktopOverlayEnabled, desktopOverlayBackgroundOpacity, desktopOverlayTextSize, desktopOverlayTopLeft
        case watchlistCoins = "addedCoins"
    }

    /// Read once to migrate: the overlay had small / medium / large sizes and saved its bottom-left corner (until 2026-10-16).
    private enum LegacyKeys: String, CodingKey {
        case desktopOverlaySize, desktopOverlayOrigin
    }

    init() {}

    /// Decodes field by field: a missing field (older data) or an unknown enum value (data from a newer version)
    /// falls back for that field only. Failing the whole decode would reset the watchlist and overwrite it on the next save.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AppSettings()
        func value<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T {
            (try? c.decodeIfPresent(T.self, forKey: key)) ?? fallback
        }
        launchAtLogin = value(.launchAtLogin, d.launchAtLogin)
        language = value(.language, d.language)
        baseCurrency = value(.baseCurrency, d.baseCurrency)
        priceChangeBasis = value(.priceChangeBasis, d.priceChangeBasis)
        priceColorEnabled = value(.priceColorEnabled, d.priceColorEnabled)
        colorScheme = value(.colorScheme, d.colorScheme)
        customUpColorHex = value(.customUpColorHex, d.customUpColorHex)
        customDownColorHex = value(.customDownColorHex, d.customDownColorHex)
        priceChangeNotificationEnabled = value(.priceChangeNotificationEnabled, d.priceChangeNotificationEnabled)
        alertStyle = value(.alertStyle, d.alertStyle)
        notchAlertDisplays = value(.notchAlertDisplays, d.notchAlertDisplays)
        notchAlertSound = value(.notchAlertSound, d.notchAlertSound)
        pollingInterval = value(.pollingInterval, d.pollingInterval)
        showMenuBarBackground = value(.showMenuBarBackground, d.showMenuBarBackground)
        menuBarContent = value(.menuBarContent, d.menuBarContent)
        showMenuBarCoinSymbol = value(.showMenuBarCoinSymbol, d.showMenuBarCoinSymbol)
        desktopOverlayEnabled = value(.desktopOverlayEnabled, d.desktopOverlayEnabled)
        desktopOverlayBackgroundOpacity = min(max(value(.desktopOverlayBackgroundOpacity, d.desktopOverlayBackgroundOpacity), 0), 1)
        desktopOverlayTextSize = value(.desktopOverlayTextSize, d.desktopOverlayTextSize)
        desktopOverlayTopLeft = (try? c.decodeIfPresent(DesktopOverlayOrigin.self, forKey: .desktopOverlayTopLeft)) ?? Self.legacyTopLeft(decoder)
        displayedCoinId = value(.displayedCoinId, d.displayedCoinId)
        if c.contains(.watchlistCoins) {
            // A broken entry drops only that entry.
            let items = (try? c.decode([LossyDecodable<WatchlistCoin>].self, forKey: .watchlistCoins)) ?? []
            watchlistCoins = items.compactMap(\.value)
        }
    }

    /// Saved bottom-left corner of an older version, moved up by the height of the size it was saved with
    /// (small / medium 170pt, large 382pt; medium was the default), so the panel keeps its top edge.
    private static func legacyTopLeft(_ decoder: Decoder) -> DesktopOverlayOrigin? {
        guard let legacy = try? decoder.container(keyedBy: LegacyKeys.self),
              let origin = try? legacy.decodeIfPresent(DesktopOverlayOrigin.self, forKey: .desktopOverlayOrigin)
        else { return nil }
        let size = (try? legacy.decodeIfPresent(String.self, forKey: .desktopOverlaySize)) ?? nil
        return DesktopOverlayOrigin(x: origin.x, y: origin.y + (size == "large" ? 382 : 170))
    }
}

/// The time window used to display price changes. Alert rules have their own reference prices.
enum PriceChangeBasis: String, Codable, CaseIterable, Sendable {
    case rolling24h, utc0, utc8

    var utcOffset: Int? {
        switch self {
        case .rolling24h: nil
        case .utc0: 0
        case .utc8: 8
        }
    }

    var titleKey: String {
        switch self {
        case .rolling24h: "priceChange.rolling24h"
        case .utc0: "priceChange.utc0"
        case .utc8: "priceChange.utc8"
        }
    }

    var dayLabelKey: String? {
        switch self {
        case .rolling24h: nil
        case .utc0: "priceChange.dayUTC0"
        case .utc8: "priceChange.dayUTC8"
        }
    }

    func dayStart(at date: Date) -> Date? {
        guard let utcOffset else { return nil }
        let offset = Double(utcOffset * 3600)
        let day: TimeInterval = 86_400
        return Date(timeIntervalSince1970: floor((date.timeIntervalSince1970 + offset) / day) * day - offset)
    }

    func includes(_ quoteDate: Date?, at date: Date) -> Bool {
        self == .rolling24h || quoteDate.flatMap { dayStart(at: $0) } == dayStart(at: date)
    }
}

/// Decodes to nil instead of throwing, for element-wise tolerant array decoding.
private struct LossyDecodable<Value: Decodable>: Decodable {
    let value: Value?

    init(from decoder: Decoder) throws {
        value = try? Value(from: decoder)
    }
}

/// Price alert condition: above a price, below a price, or a % move from the reference price.
enum CoinAlertKind: String, Codable, CaseIterable, Identifiable, Hashable {
    case above
    case below
    case change
    case notSet

    var id: String { rawValue }

    @MainActor
    var menuTitle: String {
        switch self {
        case .above:  return loc("alertKind.above")
        case .below:  return loc("alertKind.below")
        case .change: return loc("alertKind.change")
        case .notSet: return loc("alertKind.notSet")
        }
    }
}

struct WatchlistCoin: Codable, Identifiable, Hashable {
    let coinId: String
    var alertKind: CoinAlertKind
    /// Meaning depends on alertKind: Above/Below is a price threshold in **USD**; Change is a percentage.
    var notificationThreshold: Double
    var id: String { coinId }

    enum CodingKeys: String, CodingKey {
        case coinId
        case alertKind
        case notificationThreshold
    }

    init(coinId: String, alertKind: CoinAlertKind = .notSet, notificationThreshold: Double = 0) {
        self.coinId = coinId
        self.alertKind = alertKind
        self.notificationThreshold = notificationThreshold
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        coinId = try c.decode(String.self, forKey: .coinId)
        alertKind = (try? c.decodeIfPresent(CoinAlertKind.self, forKey: .alertKind)) ?? .change
        notificationThreshold = (try? c.decodeIfPresent(Double.self, forKey: .notificationThreshold))
            ?? Constants.Defaults.defaultNotificationThreshold
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(coinId, forKey: .coinId)
        try c.encode(alertKind, forKey: .alertKind)
        try c.encode(notificationThreshold, forKey: .notificationThreshold)
    }

    static func == (lhs: WatchlistCoin, rhs: WatchlistCoin) -> Bool { lhs.coinId == rhs.coinId }
    func hash(into hasher: inout Hasher) { hasher.combine(coinId) }
}

enum BaseCurrency: String, Codable, CaseIterable, Identifiable {
    case usd = "USD"
    case cny = "CNY"
    case krw = "KRW"
    case hkd = "HKD"
    case jpy = "JPY"
    case twd = "TWD"
    case sgd = "SGD"
    case myr = "MYR"
    case aud = "AUD"
    case cad = "CAD"
    case eur = "EUR"
    case gbp = "GBP"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .usd, .cad, .aud, .sgd: return "$"
        case .cny, .jpy: return "¥"
        case .krw: return "₩"
        case .hkd: return "HK$"
        case .twd: return "NT$"
        case .myr: return "RM"
        case .eur: return "€"
        case .gbp: return "£"
        }
    }

    @MainActor
    var displayName: String {
        switch self {
        case .usd: return "USD"
        case .cny: return "CNY"
        case .krw: return "KRW"
        case .hkd: return "HKD"
        case .jpy: return "JPY"
        case .twd: return "TWD"
        case .sgd: return "SGD"
        case .myr: return "MYR"
        case .aud: return "AUD"
        case .cad: return "CAD"
        case .eur: return "EUR"
        case .gbp: return "GBP"
        }
    }
}

/// What the menu bar item shows: the selected coin's price, or the app icon only.
enum MenuBarContent: String, Codable, CaseIterable, Identifiable {
    case price
    case icon

    var id: String { rawValue }

    @MainActor
    var displayName: String {
        switch self {
        case .price: return loc("menubarContent.price")
        case .icon:  return loc("menubarContent.icon")
        }
    }
}

/// How a price alert is presented.
enum AlertStyle: String, Codable, CaseIterable, Identifiable {
    case notification
    case notch

    var id: String { rawValue }

    @MainActor
    var displayName: String {
        switch self {
        case .notification: return loc("alerts.style.notification")
        case .notch:        return loc("alerts.style.notch")
        }
    }
}

/// Displays that show a notch alert: every display, the one with the pointer, or the main display (the one with
/// the menu bar in System Settings → Displays).
enum NotchAlertDisplays: String, Codable, CaseIterable, Identifiable {
    case all
    case active
    case main

    var id: String { rawValue }

    @MainActor
    var displayName: String {
        switch self {
        case .all:    return loc("alerts.displays.all")
        case .active: return loc("alerts.displays.active")
        case .main:   return loc("alerts.displays.main")
        }
    }
}

enum DesktopOverlayTextSize: String, Codable, CaseIterable, Identifiable {
    case normal
    case large

    var id: String { rawValue }

    @MainActor
    var displayName: String {
        switch self {
        case .normal: return loc("desktop.textSize.normal")
        case .large:  return loc("desktop.textSize.large")
        }
    }
}

struct DesktopOverlayOrigin: Codable, Equatable {
    var x: Double
    var y: Double
}

enum PriceColorScheme: String, Codable, CaseIterable, Identifiable {
    case greenUpRedDown = "greenUpRedDown"
    case redUpGreenDown = "redUpGreenDown"
    case custom = "custom"
    var id: String { rawValue }
    @MainActor
    var displayName: String {
        switch self {
        case .greenUpRedDown: return loc("colorScheme.greenUpRedDown")
        case .redUpGreenDown: return loc("colorScheme.redUpGreenDown")
        case .custom:         return loc("colorScheme.custom")
        }
    }
}
