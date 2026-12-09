import CoreGraphics
import Testing
@testable import Coinscal

@MainActor
@Suite struct NotchAlertTests {
    // MARK: - Geometry

    /// Touch screen MacBook Pro (measured): a 59pt gap between the auxiliary areas in a 40pt band.
    private let pillScreen = NotchAlertScreenMetrics(
        frame: CGRect(x: 0, y: 0, width: 1512, height: 993),
        safeAreaTop: 40, auxiliaryLeftWidth: 726.5, auxiliaryRightWidth: 726.5, menuBarHeight: 45
    )
    /// 14-inch MacBook Pro with the classic notch.
    private let notchScreen = NotchAlertScreenMetrics(
        frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
        safeAreaTop: 32, auxiliaryLeftWidth: 664, auxiliaryRightWidth: 664, menuBarHeight: 37
    )
    /// External display to the right of the built-in one, without a cutout.
    private let plainScreen = NotchAlertScreenMetrics(
        frame: CGRect(x: 1512, y: 175, width: 1080, height: 1920),
        safeAreaTop: 0, auxiliaryLeftWidth: nil, auxiliaryRightWidth: nil, menuBarHeight: 30
    )

    @Test func pillCutoutFloatsInsideTheMenuBarBand() {
        let g = NotchAlertGeometry(metrics: pillScreen)
        #expect(g.kind == .pill)
        #expect(!g.attachedToTop)
        #expect(g.collapsed.width <= 59, "the collapsed island stays inside the cutout")
        #expect(g.collapsed.minY > 0 && g.collapsed.maxY < 40, "the pill floats below the top edge")
        #expect(g.collapsedCornerRadius == g.collapsed.height / 2, "a capsule")
        #expect(g.expandedCornerRadius == g.expanded.height / 2, "the expanded island is a capsule too")
        #expect(g.logoFrame.minX == g.logoFrame.minY, "the logo is concentric with the rounded end")
        #expect(g.expanded.height - g.logoFrame.maxY == g.logoFrame.minY)
        #expect(g.textFrame.minY >= g.collapsed.height, "the text stays below the camera")
        #expect(g.expanded.width == 320)
        #expect(g.expanded.minY == g.collapsed.minY, "it grows down and sideways from the pill's top")
        #expect(g.expanded.contains(g.collapsed))
        #expect(abs(g.expanded.midX - g.collapsed.midX) < 0.01)
        #expect(abs(g.collapsed.midX - g.windowFrame.width / 2) <= 0.5, "centered on the cutout")
        #expect(g.windowFrame.maxY == pillScreen.frame.maxY)
    }

    @Test func classicNotchHangsFromTheTopEdge() {
        let g = NotchAlertGeometry(metrics: notchScreen)
        #expect(g.kind == .notch)
        #expect(g.attachedToTop)
        #expect(g.collapsed.minY == 0)
        #expect(g.collapsed.width == 184)
        #expect(g.collapsed.height == 32)
        #expect(g.expanded.minY == 0)
        #expect(g.expanded.contains(g.collapsed))
        #expect(g.textFrame.minY >= 32 && g.logoFrame.minY >= 32, "the content sits below the notch")
        #expect(g.expanded.width >= 184 + 2 * 70)
        #expect(g.windowFrame.maxY == notchScreen.frame.maxY)
    }

    @Test func screenWithoutCutoutDropsInFromAboveTheEdge() {
        let g = NotchAlertGeometry(metrics: plainScreen)
        #expect(g.kind == .none)
        #expect(g.collapsed.maxY < 0, "hidden above the window's top edge")
        #expect(g.expanded.minY > 0)
        #expect(g.logoFrame.minX == g.logoFrame.minY, "the logo is concentric with the rounded end")
        #expect(g.windowFrame.maxY == plainScreen.frame.maxY)
        #expect(abs(g.windowFrame.midX - plainScreen.frame.midX) <= 0.5)
    }

    @Test func windowStaysOnItsScreen() {
        for metrics in [pillScreen, notchScreen, plainScreen] {
            let g = NotchAlertGeometry(metrics: metrics)
            #expect(metrics.frame.contains(g.windowFrame))
            #expect(g.windowFrame.width >= g.expanded.maxX && g.windowFrame.height >= g.expanded.maxY)
            let island = CGRect(origin: .zero, size: g.expanded.size)
            #expect(island.contains(g.logoFrame) && island.contains(g.textFrame))
            #expect(g.textFrame.minX > g.logoFrame.maxX)
        }
    }

    // MARK: - Queue

    private func message(_ coinID: String, change: Double = 3) -> PriceAlertMessage {
        let coin = Coin(id: coinID, symbol: coinID.uppercased(), name: coinID, rank: nil, logoAssetName: nil, logoURL: nil, currentPrice: 100)
        return PriceAlertMessage(coin: coin, alertKind: .change, threshold: 2, changePercent: change, baseCurrency: .usd, usdToTargetRate: 1)
    }

    @Test func queueReplacesAWaitingAlertForTheSameCoin() {
        var queue = NotchAlertQueue()
        queue.enqueue(message("btc", change: 2))
        queue.enqueue(message("eth"))
        queue.enqueue(message("btc", change: 4))
        #expect(queue.items.map(\.coinID) == ["eth", "btc"])
        #expect(queue.items.last?.changeText == "+4.00%")
    }

    @Test func queueDropsTheOldestBeyondTheLimit() {
        var queue = NotchAlertQueue()
        for i in 0..<(NotchAlertQueue.limit + 2) { queue.enqueue(message("coin\(i)")) }
        #expect(queue.items.count == NotchAlertQueue.limit)
        #expect(queue.dequeue()?.coinID == "coin2")
    }

    // MARK: - Message and dispatch

    @Test func messageShowsPriceAndChange() {
        var coin = Coin(id: "bitcoin", symbol: "BTC", name: "Bitcoin", rank: 1, logoAssetName: nil, logoURL: nil, currentPrice: 65_000)
        coin.priceChangePercent = 1.25
        let down = PriceAlertMessage(coin: coin, alertKind: .change, threshold: 2, changePercent: -2.5, baseCurrency: .usd, usdToTargetRate: 1)
        #expect(down.direction == .down)
        #expect(down.changeText == "-2.50%", "the move that fired the alert")
        #expect(down.priceText == PriceFormatter.format(65_000, currency: .usd))
        #expect(down.title == String(format: loc("notification.priceAlert.title"), "Bitcoin"))

        let above = PriceAlertMessage(coin: coin, alertKind: .above, threshold: 60_000, changePercent: 0, baseCurrency: .usd, usdToTargetRate: 1)
        #expect(above.direction == .up)
        #expect(above.changeText == "+1.25%", "the coin's price change")
        #expect(above.subtitle.contains(PriceFormatter.format(60_000, currency: .usd)), "the sentence names the crossed threshold")

        coin.priceChangePercent = nil
        let unknown = PriceAlertMessage(coin: coin, alertKind: .below, threshold: 70_000, changePercent: 0, baseCurrency: .usd, usdToTargetRate: 1)
        #expect(unknown.changeText == nil && unknown.direction == nil)
    }

    @Test func dispatcherFollowsTheAlertStyle() {
        let system = SpyNotifier()
        let notch = SpyNotifier()
        var style = AlertStyle.notification
        let dispatcher = PriceAlertDispatcher(style: { style }, notification: system, notch: notch)
        let coin = Coin(id: "bitcoin", symbol: "BTC", name: "Bitcoin", rank: 1, logoAssetName: nil, logoURL: nil)

        dispatcher.sendPriceAlert(coin: coin, alertKind: .change, threshold: 2, changePercent: 3, baseCurrency: .usd, usdToTargetRate: 1)
        style = .notch
        dispatcher.sendPriceAlert(coin: coin, alertKind: .change, threshold: 2, changePercent: 4, baseCurrency: .usd, usdToTargetRate: 1)

        #expect(system.calls.map(\.changePercent) == [3])
        #expect(notch.calls.map(\.changePercent) == [4])
    }
}
