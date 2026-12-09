import SwiftUI

/// State shared by the island windows on every display, so they open, swap, and close together.
@MainActor
final class NotchAlertModel: ObservableObject {
    @Published var isExpanded = false
    @Published var message: PriceAlertMessage?
    /// Changes on every shown alert, so a repeated alert for the same coin still swaps its content.
    @Published var messageID = 0
    @Published var upColor: Color = .green
    @Published var downColor: Color = .red
    var onHoverChange: (Bool) -> Void = { _ in }
    var onClick: () -> Void = {}
}

/// Spring timings modeled on the iPhone's Dynamic Island: a quick expansion with a light bounce, and a calmer
/// collapse without overshoot, so the island settles back into the cutout instead of bouncing past it.
enum NotchAlertMotion {
    static let expand = Animation.spring(duration: 0.5, bounce: 0.3)
    static let collapse = Animation.spring(duration: 0.42, bounce: 0.04)
    static let swap = Animation.spring(duration: 0.4, bounce: 0.2)
    /// Time until the collapse has settled and the window can be removed.
    static let collapseSettle: Duration = .milliseconds(480)
}

struct NotchAlertView: View {
    @ObservedObject var model: NotchAlertModel
    let geometry: NotchAlertGeometry
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// With Reduce Motion the island keeps its expanded shape and only fades.
    private var showsExpandedShape: Bool { model.isExpanded || reduceMotion }
    private var rect: CGRect { showsExpandedShape ? geometry.expanded : geometry.collapsed }

    private var shape: NotchAlertShape {
        NotchAlertShape(
            attachedToTop: geometry.attachedToTop,
            cornerRadius: showsExpandedShape ? geometry.expandedCornerRadius : geometry.collapsedCornerRadius,
            flare: showsExpandedShape ? geometry.expandedFlare : geometry.collapsedFlare
        )
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Shadow only for an island that floats over content; a notch island continues the black bezel.
            if !geometry.attachedToTop {
                placed(shape.fill(Color.black))
                    .shadow(color: .black.opacity(model.isExpanded ? 0.28 : 0), radius: 14, y: 5)
            }
            ZStack(alignment: .topLeading) {
                placed(
                    shape.fill(Color.black)
                        .contentShape(shape)
                        .onHover { model.onHoverChange($0) }
                        .onTapGesture { model.onClick() }
                )
                if model.isExpanded, let message = model.message {
                    NotchAlertContent(message: message, geometry: geometry, upColor: model.upColor, downColor: model.downColor)
                        .frame(width: geometry.expanded.width, height: geometry.expanded.height, alignment: .topLeading)
                        .offset(x: geometry.expanded.minX, y: geometry.expanded.minY)
                        .id(model.messageID)
                        .allowsHitTesting(false)
                        .transition(contentTransition)
                }
            }
            .mask(alignment: .topLeading) { placed(shape.fill(Color.black)) }
        }
        .frame(width: geometry.windowFrame.width, height: geometry.windowFrame.height, alignment: .topLeading)
        .opacity(reduceMotion && !model.isExpanded ? 0 : 1)
        .environment(\.colorScheme, .dark)
    }

    /// Places a view at the island's current rect; the rect animates with the expand / collapse spring.
    private func placed(_ view: some View) -> some View {
        view
            .frame(width: rect.width, height: rect.height)
            .offset(x: rect.minX, y: rect.minY)
    }

    /// Content blurs and scales in from the top as the island grows, and fades out quickly before it shrinks.
    private var contentTransition: AnyTransition {
        if reduceMotion { return .opacity }
        return .asymmetric(
            insertion: .modifier(
                active: NotchAlertReveal(blur: 10, scale: 0.82, opacity: 0),
                identity: NotchAlertReveal(blur: 0, scale: 1, opacity: 1)
            )
            .animation(.spring(duration: 0.45, bounce: 0.2).delay(0.08)),
            removal: .modifier(
                active: NotchAlertReveal(blur: 8, scale: 0.92, opacity: 0),
                identity: NotchAlertReveal(blur: 0, scale: 1, opacity: 1)
            )
            .animation(.easeOut(duration: 0.14))
        )
    }
}

private struct NotchAlertReveal: ViewModifier {
    let blur: CGFloat
    let scale: CGFloat
    let opacity: Double

    func body(content: Content) -> some View {
        content
            .blur(radius: blur)
            .scaleEffect(scale, anchor: .top)
            .opacity(opacity)
    }
}

/// The logo on the left, concentric with the island's rounded end; beside it, below the cutout, the name with the
/// colored change and the current price on one line, and the alert sentence below.
private struct NotchAlertContent: View {
    let message: PriceAlertMessage
    let geometry: NotchAlertGeometry
    let upColor: Color
    let downColor: Color

    private var changeColor: Color {
        switch message.direction {
        case .up: upColor
        case .down: downColor
        case nil: .white
        }
    }

    var body: some View {
        let logo = geometry.logoFrame
        let text = geometry.textFrame
        ZStack(alignment: .topLeading) {
            CoinLogoView(coinID: message.coinID, assetName: message.logoAssetName, urlString: message.logoURL, symbol: message.symbol)
                .frame(width: logo.width, height: logo.height)
                .offset(x: logo.minX, y: logo.minY)

            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(verbatim: message.name)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Group {
                        if let change = message.changeText {
                            Text(verbatim: change)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(changeColor)
                        }
                        Text(verbatim: message.priceText)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                    .monospacedDigit()
                    .lineLimit(1)
                    .fixedSize()
                }
                // The alert sentence of the system notification: it names the condition that fired.
                Text(verbatim: message.subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.62))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .frame(width: text.width, height: text.height)
            .offset(x: text.minX, y: text.minY)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(message.title). \(message.subtitle)"))
    }
}

/// The island outline. A notch island hangs from the top edge: square top with concave flares into the edge and
/// rounded bottom corners. A floating island (pill cutout or none) is a continuous rounded rectangle, a capsule
/// when the radius is half its height.
struct NotchAlertShape: Shape {
    var attachedToTop: Bool
    var cornerRadius: CGFloat
    var flare: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(cornerRadius, flare) }
        set {
            cornerRadius = newValue.first
            flare = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        guard attachedToTop else {
            let radius = min(cornerRadius, rect.height / 2, rect.width / 2)
            return Path(roundedRect: rect, cornerRadius: radius, style: .continuous)
        }
        let flare = min(flare, rect.width / 4)
        let body = rect.insetBy(dx: flare, dy: 0)
        let radius = min(cornerRadius, body.height / 2, body.width / 2)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: body.minX, y: rect.minY + flare), control: CGPoint(x: body.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: body.minX, y: body.maxY - radius))
        path.addQuadCurve(to: CGPoint(x: body.minX + radius, y: body.maxY), control: CGPoint(x: body.minX, y: body.maxY))
        path.addLine(to: CGPoint(x: body.maxX - radius, y: body.maxY))
        path.addQuadCurve(to: CGPoint(x: body.maxX, y: body.maxY - radius), control: CGPoint(x: body.maxX, y: body.maxY))
        path.addLine(to: CGPoint(x: body.maxX, y: rect.minY + flare))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY), control: CGPoint(x: body.maxX, y: rect.minY))
        path.closeSubpath()
        return path
    }
}
