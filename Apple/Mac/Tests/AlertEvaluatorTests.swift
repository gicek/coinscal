import Testing
@testable import Coinscal

@Suite struct AlertEvaluatorTests {
    private func coin(_ kind: CoinAlertKind, _ threshold: Double) -> WatchlistCoin {
        WatchlistCoin(coinId: "bitcoin", alertKind: kind, notificationThreshold: threshold)
    }

    private func triggers(
        _ kind: CoinAlertKind,
        threshold: Double,
        newPrice: Double = 100,
        changeFromRef: Double = 0,
        referencePrice: Double? = nil
    ) -> Bool {
        AlertEvaluator.shouldTriggerPriceAlert(
            newPrice: newPrice,
            changeFromRef: changeFromRef,
            watchlistCoin: coin(kind, threshold),
            referencePrice: referencePrice
        )
    }

    @Test func changeTriggersAtThresholdInEitherDirection() {
        #expect(triggers(.change, threshold: 2, changeFromRef: 2))
        #expect(triggers(.change, threshold: 2, changeFromRef: -2.5))
        #expect(!triggers(.change, threshold: 2, changeFromRef: 1.99))
    }

    @Test func notSetNeverTriggers() {
        #expect(!triggers(.notSet, threshold: 0, changeFromRef: 50))
    }

    @Test func aboveComparesInUSDAndOnlyOnCrossing() {
        #expect(triggers(.above, threshold: 100, newPrice: 101, referencePrice: 99))
        #expect(!triggers(.above, threshold: 100, newPrice: 101, referencePrice: 100.5), "already above: no repeat alert")
        #expect(!triggers(.above, threshold: 100, newPrice: 101, referencePrice: nil), "no reference price: a crossing cannot be known")
        #expect(!triggers(.above, threshold: 100, newPrice: 99, referencePrice: 90))
    }

    @Test func belowOnlyOnCrossing() {
        #expect(triggers(.below, threshold: 100, newPrice: 95, referencePrice: 105))
        #expect(!triggers(.below, threshold: 100, newPrice: 95, referencePrice: 98))
        #expect(!triggers(.below, threshold: 100, newPrice: 105, referencePrice: 110))
        #expect(!triggers(.below, threshold: 100, newPrice: 95, referencePrice: nil))
    }

    @Test func referencePriceFollowsPriceWhileOnFarSideOfAboveThreshold() {
        var c = Coin(id: "bitcoin", symbol: "BTC", name: "Bitcoin", rank: 1, logoAssetName: nil, logoURL: nil, referencePrice: 90)
        AlertEvaluator.updateReferencePriceAfterNoTrigger(coin: &c, newPrice: 95, watchlistCoin: coin(.above, 100))
        #expect(c.referencePrice == 95)
        AlertEvaluator.updateReferencePriceAfterNoTrigger(coin: &c, newPrice: 120, watchlistCoin: coin(.above, 100))
        #expect(c.referencePrice == 95, "stops following once past the threshold, so a later re-crossing still alerts")
    }

    /// After an alert, a price wavering around the threshold doesn't re-arm it until it moves 0.5% back.
    @Test func aboveAndBelowRearmOnlyAfterMovingBackPastTheThreshold() {
        var c = Coin(id: "bitcoin", symbol: "BTC", name: "Bitcoin", rank: 1, logoAssetName: nil, logoURL: nil, referencePrice: 101)
        AlertEvaluator.updateReferencePriceAfterNoTrigger(coin: &c, newPrice: 99.8, watchlistCoin: coin(.above, 100))
        #expect(c.referencePrice == 101, "0.2% below: not re-armed")
        #expect(!triggers(.above, threshold: 100, newPrice: 100.3, referencePrice: c.referencePrice))
        AlertEvaluator.updateReferencePriceAfterNoTrigger(coin: &c, newPrice: 99.4, watchlistCoin: coin(.above, 100))
        #expect(c.referencePrice == 99.4)
        #expect(triggers(.above, threshold: 100, newPrice: 100.3, referencePrice: c.referencePrice), "re-armed after 0.6% below")

        var d = Coin(id: "bitcoin", symbol: "BTC", name: "Bitcoin", rank: 1, logoAssetName: nil, logoURL: nil, referencePrice: 99)
        AlertEvaluator.updateReferencePriceAfterNoTrigger(coin: &d, newPrice: 100.4, watchlistCoin: coin(.below, 100))
        #expect(d.referencePrice == 99)
        AlertEvaluator.updateReferencePriceAfterNoTrigger(coin: &d, newPrice: 100.6, watchlistCoin: coin(.below, 100))
        #expect(d.referencePrice == 100.6)
    }

    @Test func changeKeepsFirstReferencePrice() {
        var c = Coin(id: "bitcoin", symbol: "BTC", name: "Bitcoin", rank: 1, logoAssetName: nil, logoURL: nil, referencePrice: 100)
        AlertEvaluator.updateReferencePriceAfterNoTrigger(coin: &c, newPrice: 101, watchlistCoin: coin(.change, 2))
        #expect(c.referencePrice == 100)
    }

    @Test func clampsThresholdPerKind() {
        #expect(AlertEvaluator.clampAlertThreshold(0.1, kind: .change) == 0.5)
        #expect(AlertEvaluator.clampAlertThreshold(500, kind: .change) == 200)
        #expect(AlertEvaluator.clampAlertThreshold(-5, kind: .above) == 1)
        #expect(AlertEvaluator.clampAlertThreshold(65_000, kind: .below) == 65_000)
        #expect(AlertEvaluator.clampAlertThreshold(-1, kind: .notSet) == 0)
    }
}
