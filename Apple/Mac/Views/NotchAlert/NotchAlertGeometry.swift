import AppKit

/// What a screen has at the top center, read from the public safe-area API: macOS reports the menu bar band as
/// `safeAreaInsets.top` and the usable space beside the cutout as `auxiliaryTopLeftArea` / `auxiliaryTopRightArea`.
/// There is no API for the cutout's outline, so its size is derived from the gap between the two areas.
struct NotchAlertScreenMetrics: Equatable {
    /// Screen frame in global AppKit coordinates (origin bottom-left).
    var frame: CGRect
    var safeAreaTop: CGFloat
    var auxiliaryLeftWidth: CGFloat?
    var auxiliaryRightWidth: CGFloat?
    /// Height of the menu bar band; 0 when the menu bar hides automatically.
    var menuBarHeight: CGFloat

    @MainActor
    init(screen: NSScreen) {
        frame = screen.frame
        safeAreaTop = screen.safeAreaInsets.top
        auxiliaryLeftWidth = screen.auxiliaryTopLeftArea.map(\.width)
        auxiliaryRightWidth = screen.auxiliaryTopRightArea.map(\.width)
        menuBarHeight = max(screen.frame.maxY - screen.visibleFrame.maxY, 0)
    }

    init(frame: CGRect, safeAreaTop: CGFloat, auxiliaryLeftWidth: CGFloat?, auxiliaryRightWidth: CGFloat?, menuBarHeight: CGFloat) {
        self.frame = frame
        self.safeAreaTop = safeAreaTop
        self.auxiliaryLeftWidth = auxiliaryLeftWidth
        self.auxiliaryRightWidth = auxiliaryRightWidth
        self.menuBarHeight = menuBarHeight
    }
}

/// Where the island sits on one screen, in the alert window's coordinates (origin top-left, y down, as in SwiftUI).
/// The island grows from `collapsed` to `expanded` and shrinks back.
struct NotchAlertGeometry: Equatable {
    enum Kind: Equatable {
        /// A notch joined to the top edge (MacBook Pro and Air since 2021): the island hangs from the edge.
        case notch
        /// A pill-shaped cutout below the top edge (touch screen MacBook Pro): the island floats around it.
        case pill
        /// No cutout (external displays, older Macs): a virtual island drops in from above the top edge.
        case none
    }

    enum Layout {
        /// Cutouts narrower than this are pills; the classic notch is about 180–200pt wide.
        static let pillMaxWidth: CGFloat = 120
        /// The pill is assumed to be centered in the menu bar band and inset this much from the band's edges and
        /// from the auxiliary areas, so the collapsed island stays inside the cutout and can't be seen.
        static let pillVerticalInset: CGFloat = 6
        static let pillHorizontalInset: CGFloat = 2
        static let pillMaxHeight: CGFloat = 28
        /// Concave top corners where a notch island meets the top edge, as the hardware notch has.
        static let notchCollapsedFlare: CGFloat = 4
        static let notchExpandedFlare: CGFloat = 10
        static let notchCollapsedRadius: CGFloat = 8
        static let notchExpandedRadius: CGFloat = 22
        /// The virtual island of a screen without a cutout.
        static let virtualCollapsedSize = CGSize(width: 96, height: 22)
        static let virtualTopInset: CGFloat = 5

        /// Width of a floating island; a notch island also clears the notch on both sides.
        static let floatingWidth: CGFloat = 320
        static let notchSideWidth: CGFloat = 70
        /// Title and subtitle lines.
        static let textHeight: CGFloat = 36
        static let logoTextSpacing: CGFloat = 12
        static let trailingPadding: CGFloat = 24
        /// Gap between the cutout's bottom and the text.
        static let cutoutClearance: CGFloat = 4
        /// Pill: a 44pt logo, inset equally from the top, left, and bottom of a capsule, so it is concentric with
        /// the rounded end.
        static let pillLogoSize: CGFloat = 44
        static let pillBottomPadding: CGFloat = 18
        /// No cutout: a 40pt logo concentric with a 64pt capsule.
        static let virtualLogoSize: CGFloat = 40
        static let virtualInset: CGFloat = 12
        /// Notch: the logo and text sit below the notch band.
        static let notchLogoSize: CGFloat = 40
        static let notchSidePadding: CGFloat = 16
        static let notchBottomPadding: CGFloat = 14
        /// Transparent room around the island for the shadow and the spring's overshoot.
        static let windowMargin: CGFloat = 32
    }

    let kind: Kind
    /// Frame of the alert window in global AppKit coordinates, flush with the top of the screen.
    let windowFrame: CGRect
    let collapsed: CGRect
    let expanded: CGRect
    let collapsedCornerRadius: CGFloat
    let expandedCornerRadius: CGFloat
    /// Concave top corners; nonzero only for `.notch`.
    let collapsedFlare: CGFloat
    let expandedFlare: CGFloat
    /// Logo and text block within `expanded`; the text stays below the cutout.
    let logoFrame: CGRect
    let textFrame: CGRect

    var attachedToTop: Bool { kind == .notch }

    init(metrics m: NotchAlertScreenMetrics) {
        typealias L = Layout
        let gap: CGFloat? = {
            guard m.safeAreaTop > 0, let left = m.auxiliaryLeftWidth, let right = m.auxiliaryRightWidth else { return nil }
            let width = m.frame.width - left - right
            return width > 0 ? width : nil
        }()
        // The cutout's center in screen-local x: the gap between the auxiliary areas.
        let cutoutCenterX: CGFloat = {
            guard gap != nil, let left = m.auxiliaryLeftWidth, let right = m.auxiliaryRightWidth else { return m.frame.width / 2 }
            return left + (m.frame.width - left - right) / 2
        }()

        let kind: Kind
        let cutoutLocal: CGRect  // cutout (or virtual island) in screen-local top-left coordinates
        let expandedWidth: CGFloat
        let expandedHeight: CGFloat
        let expandedTop: CGFloat
        let expandedRadius: CGFloat
        let collapsedRadius: CGFloat
        let collapsedFlare: CGFloat
        let expandedFlare: CGFloat
        let logo: CGRect
        let textX: CGFloat
        let textTop: CGFloat
        let textBottom: CGFloat

        if let gap, gap >= L.pillMaxWidth {
            kind = .notch
            cutoutLocal = CGRect(x: cutoutCenterX - gap / 2, y: 0, width: gap, height: m.safeAreaTop)
            collapsedFlare = L.notchCollapsedFlare
            expandedFlare = L.notchExpandedFlare
            collapsedRadius = L.notchCollapsedRadius
            expandedRadius = L.notchExpandedRadius
            expandedWidth = max(L.floatingWidth, gap + 2 * L.notchSideWidth) + 2 * expandedFlare
            expandedTop = 0
            let rowTop = m.safeAreaTop + L.cutoutClearance
            let rowHeight = max(L.notchLogoSize, L.textHeight)
            expandedHeight = rowTop + rowHeight + L.notchBottomPadding
            logo = CGRect(x: expandedFlare + L.notchSidePadding, y: rowTop, width: L.notchLogoSize, height: L.notchLogoSize)
            textX = logo.maxX + L.logoTextSpacing
            textTop = rowTop
            textBottom = rowTop + rowHeight
        } else if let gap {
            kind = .pill
            let height = min(m.safeAreaTop - 2 * L.pillVerticalInset, L.pillMaxHeight)
            let width = max(gap - 2 * L.pillHorizontalInset, height)
            cutoutLocal = CGRect(x: cutoutCenterX - width / 2, y: (m.safeAreaTop - height) / 2, width: width, height: height)
            collapsedFlare = 0
            expandedFlare = 0
            collapsedRadius = height / 2
            expandedWidth = L.floatingWidth
            expandedTop = cutoutLocal.minY
            textTop = height + L.cutoutClearance
            expandedHeight = textTop + L.textHeight + L.pillBottomPadding
            expandedRadius = expandedHeight / 2
            let inset = (expandedHeight - L.pillLogoSize) / 2
            logo = CGRect(x: inset, y: inset, width: L.pillLogoSize, height: L.pillLogoSize)
            textX = logo.maxX + L.logoTextSpacing
            textBottom = textTop + L.textHeight
        } else {
            kind = .none
            let size = L.virtualCollapsedSize
            // Starts above the top edge, out of sight, and drops in while it grows.
            cutoutLocal = CGRect(x: cutoutCenterX - size.width / 2, y: -size.height - L.windowMargin, width: size.width, height: size.height)
            collapsedFlare = 0
            expandedFlare = 0
            collapsedRadius = size.height / 2
            expandedWidth = L.floatingWidth
            expandedTop = L.virtualTopInset
            expandedHeight = L.virtualLogoSize + 2 * L.virtualInset
            expandedRadius = expandedHeight / 2
            logo = CGRect(x: L.virtualInset, y: L.virtualInset, width: L.virtualLogoSize, height: L.virtualLogoSize)
            textX = logo.maxX + L.logoTextSpacing
            textTop = logo.minY
            textBottom = logo.maxY
        }

        let windowWidth = (expandedWidth + 2 * L.windowMargin).rounded(.up)
        let windowHeight = (expandedTop + expandedHeight + L.windowMargin).rounded(.up)
        // Window x in screen-local coordinates, centered on the cutout and kept on the screen.
        let windowLocalX = min(max(cutoutCenterX - windowWidth / 2, 0), max(m.frame.width - windowWidth, 0)).rounded()

        self.kind = kind
        windowFrame = CGRect(
            x: m.frame.minX + windowLocalX,
            y: m.frame.maxY - windowHeight,
            width: windowWidth,
            height: windowHeight
        )
        collapsed = cutoutLocal.offsetBy(dx: -windowLocalX, dy: 0)
        expanded = CGRect(
            x: collapsed.midX - expandedWidth / 2,
            y: expandedTop,
            width: expandedWidth,
            height: expandedHeight
        )
        collapsedCornerRadius = collapsedRadius
        expandedCornerRadius = expandedRadius
        self.collapsedFlare = collapsedFlare
        self.expandedFlare = expandedFlare
        logoFrame = logo
        textFrame = CGRect(
            x: textX,
            y: textTop,
            width: expandedWidth - expandedFlare - L.trailingPadding - textX,
            height: textBottom - textTop
        )
    }
}
