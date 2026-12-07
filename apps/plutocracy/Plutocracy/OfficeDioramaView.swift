// OfficeDioramaView: interactive 2:1 isometric pixel-art office diorama with hold-and-drag panning,
// crisp nearest-neighbor rendering, live whiteboard telemetry, and 6 tappable object hotspots.
import PlutocracyCore
import SwiftUI

/// The 6 tappable objects inside the Tier 2 isometric corporate office.
enum OfficeObject: String, CaseIterable, Identifiable, Sendable {
    case whiteboard
    case computer
    case folders
    case phone
    case newspaper
    case calendar

    var id: String { rawValue }

    var title: String {
        switch self {
        case .whiteboard: return "Whiteboard"
        case .computer: return "Computer"
        case .folders: return "Folders"
        case .phone: return "Phone"
        case .newspaper: return "Newspaper"
        case .calendar: return "Wall calendar"
        }
    }

    var subtitle: String {
        switch self {
        case .whiteboard: return "Balance sheet and Antitrust Risk"
        case .computer: return "Firm stances"
        case .folders: return "Firms and board seats"
        case .phone: return "Political offices and lobbying"
        case .newspaper: return "Quarter event briefing"
        case .calendar: return "Quarter progress and settlement"
        }
    }

    var systemImage: String {
        switch self {
        case .whiteboard: return "chart.bar.doc.horizontal"
        case .computer: return "desktopcomputer"
        case .folders: return "folder.fill"
        case .phone: return "phone.fill"
        case .newspaper: return "newspaper.fill"
        case .calendar: return "calendar"
        }
    }

    /// Verified normalized bounding box (x, y, width, height in 0...1) on OfficeTier2.png.
    var normalizedRect: CGRect {
        switch self {
        case .whiteboard: return CGRect(x: 0.57, y: 0.16, width: 0.27, height: 0.28)
        case .computer: return CGRect(x: 0.43, y: 0.41, width: 0.12, height: 0.11)
        case .folders: return CGRect(x: 0.34, y: 0.46, width: 0.09, height: 0.09)
        case .phone: return CGRect(x: 0.41, y: 0.52, width: 0.10, height: 0.07)
        case .newspaper: return CGRect(x: 0.51, y: 0.55, width: 0.13, height: 0.08)
        case .calendar: return CGRect(x: 0.84, y: 0.33, width: 0.08, height: 0.14)
        }
    }

    static func highlighted(for phaseKey: PhaseKey) -> OfficeObject {
        switch phaseKey {
        case .event: return .newspaper
        case .finance: return .computer
        case .actions: return .folders
        case .rivals, .settlement, .riskAndDoj, .runOver: return .calendar
        }
    }
}

/// Controls how the office diorama pans inside its container.
/// `.free2D` allows full 2D hold-and-drag panning (Start & main run office).
/// `.horizontalScroll` uses a native horizontal ScrollView so vertical Dashboard scrolling is never blocked.
enum OfficePanMode {
    case free2D
    case horizontalScroll
}

/// Interactive pixel-art isometric office viewport.
struct OfficeDioramaView: View {
    var selected: OfficeObject?
    var highlighted: OfficeObject?
    var focusObject: OfficeObject?
    var focusRequestID: Int = 0
    var showHints: Bool = true
    var interactive: Bool = true
    var panMode: OfficePanMode = .free2D
    var hideHotspotsFromAccessibility: Bool = false
    var dashboard: DashboardModel? = nil
    var onSelect: ((OfficeObject) -> Void)?

    @State private var panOffset: CGSize = .zero
    @GestureState private var dragDelta: CGSize = .zero
    @State private var hasPanned = false

    var body: some View {
        GeometryReader { geo in
            switch panMode {
            case .free2D:
                free2DBody(in: geo.size)
            case .horizontalScroll:
                horizontalScrollBody(in: geo.size)
            }
        }
    }

    // MARK: Free 2D panning mode (Start & main Run office)

    private func free2DBody(in viewport: CGSize) -> some View {
        let isLandscape = viewport.width > viewport.height
        let dioramaSize = computeDioramaSize(for: viewport, isLandscape: isLandscape)
        // Center initially at x = 0.62, y = 0.43 so all 6 objects (Folders at 0.34 through Calendar at 0.92)
        // sit clearly inside the viewport on first launch without dragging.
        let restOffset = CGSize(
            width: (0.50 - 0.62) * dioramaSize, // layout
            height: (0.50 - 0.43) * dioramaSize // layout
        )
        let panLimitX = max(0, (dioramaSize - viewport.width) * 0.5 + Theme.Spacing.l)
        let panLimitY = max(0, (dioramaSize - viewport.height) * 0.5 + Theme.Spacing.l)
        let rawOffset = CGSize(
            width: restOffset.width + panOffset.width + dragDelta.width,
            height: restOffset.height + panOffset.height + dragDelta.height
        )
        let clampedTotal = clampedOffset(rawOffset, maxX: panLimitX, maxY: panLimitY)
        let viewportRect = CGRect(origin: .zero, size: viewport)
        let imageOrigin = CGPoint(
            x: (viewport.width - dioramaSize) * 0.5 + clampedTotal.width, // layout
            y: (viewport.height - dioramaSize) * 0.5 + clampedTotal.height // layout
        )

        return ZStack(alignment: .topLeading) {
            Theme.Palette.dioramaCanvas

            officeSceneLayer(dioramaSize: dioramaSize)
                .position(
                    x: imageOrigin.x + dioramaSize * 0.5, // layout
                    y: imageOrigin.y + dioramaSize * 0.5 // layout
                )

            if interactive {
                hotspotOverlay(
                    dioramaSize: dioramaSize,
                    imageOrigin: imageOrigin,
                    clipRect: viewportRect
                )
            }
        }
        .frame(width: viewport.width, height: viewport.height)
        .clipped()
        .contentShape(Rectangle())
        .gesture(interactive ? panGesture(restOffset: restOffset, maxX: panLimitX, maxY: panLimitY) : nil)
        .overlay(alignment: .topLeading) {
            if interactive && showHints {
                panStatusBadge
                    .padding(Theme.Metrics.panHintPadding)
            }
        }
        .overlay(alignment: .topTrailing) {
            if interactive && (panOffset != .zero || dragDelta != .zero) {
                centerButton
                    .padding(Theme.Metrics.panHintPadding)
            }
        }
        .onChange(of: focusRequestID) { _, _ in
            guard let target = focusObject else { return }
            let desiredTotal = clampedOffset(
                CGSize(
                    width: (0.50 - target.normalizedRect.midX) * dioramaSize, // layout
                    height: (0.50 - target.normalizedRect.midY) * dioramaSize // layout
                ),
                maxX: panLimitX,
                maxY: panLimitY
            )
            withAnimation(.easeInOut(duration: 0.25)) { // visual
                panOffset = CGSize(
                    width: desiredTotal.width - restOffset.width,
                    height: desiredTotal.height - restOffset.height
                )
                hasPanned = true
            }
        }
    }

    // MARK: Horizontal scroll mode (Dashboard card; preserves vertical ScrollView scrolling)

    private func horizontalScrollBody(in viewport: CGSize) -> some View {
        let dioramaSize = min(viewport.height * 1.98, 440) // layout
        let contentWidth = max(viewport.width, dioramaSize)
        let imageX = (contentWidth - dioramaSize) * 0.5 // layout
        // Align y = 0.145 near the top edge so the full live whiteboard and all desk props fit in both 250pt and 155pt heights.
        let imageY = -0.145 * dioramaSize // layout
        let clipRect = CGRect(x: 0, y: 0, width: contentWidth, height: viewport.height)

        return ZStack(alignment: .topLeading) {
            Theme.Palette.dioramaCanvas

            ScrollViewReader { scrollProxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    ZStack(alignment: .topLeading) {
                        Color.clear
                            .frame(width: contentWidth, height: viewport.height)

                        officeSceneLayer(dioramaSize: dioramaSize)
                            .position(
                                x: imageX + dioramaSize * 0.5, // layout
                                y: imageY + dioramaSize * 0.5 // layout
                            )

                        // Anchor markers for programmatic horizontal reveal on button tap.
                        ForEach(OfficeObject.allCases) { obj in
                            Color.clear
                                .frame(width: 1, height: 1) // layout
                                .id(obj)
                                .position(
                                    x: imageX + obj.normalizedRect.midX * dioramaSize, // layout
                                    y: viewport.height * 0.5 // layout
                                )
                                .accessibilityHidden(true)
                        }

                        if interactive {
                            hotspotOverlay(
                                dioramaSize: dioramaSize,
                                imageOrigin: CGPoint(x: imageX, y: imageY),
                                clipRect: clipRect
                            )
                        }
                    }
                    .frame(width: contentWidth, height: viewport.height)
                    .clipped()
                }
                .onChange(of: focusRequestID) { _, _ in
                    guard let target = focusObject else { return }
                    withAnimation(.easeInOut(duration: 0.25)) { // visual
                        scrollProxy.scrollTo(target, anchor: .center)
                    }
                }
            }
        }
        .frame(width: viewport.width, height: viewport.height)
        .clipped()
    }

    // MARK: Shared pixel-art + live whiteboard telemetry layer

    private func officeSceneLayer(dioramaSize: CGFloat) -> some View { // layout
        ZStack(alignment: .topLeading) {
            Image(Theme.Art.officeTier2)
                .interpolation(.none)
                .resizable()
                .scaledToFit()
                .frame(width: dioramaSize, height: dioramaSize)

            if let dashboard {
                WhiteboardTelemetryOverlay(model: dashboard, dioramaSize: dioramaSize)
            }
        }
        .frame(width: dioramaSize, height: dioramaSize)
    }

    // MARK: Viewport-clipped hotspot buttons

    @ViewBuilder
    private func hotspotOverlay(
        dioramaSize: CGFloat, // layout
        imageOrigin: CGPoint,
        clipRect: CGRect
    ) -> some View {
        let group = ForEach(OfficeObject.allCases) { object in
            hotspotButton(
                for: object,
                dioramaSize: dioramaSize,
                imageOrigin: imageOrigin,
                clipRect: clipRect
            )
        }
        if hideHotspotsFromAccessibility {
            group.accessibilityHidden(true)
        } else {
            group
        }
    }

    @ViewBuilder
    private func hotspotButton(
        for object: OfficeObject,
        dioramaSize: CGFloat, // layout
        imageOrigin: CGPoint,
        clipRect: CGRect
    ) -> some View {
        let rect = object.normalizedRect
        let rawWidth = max(Theme.Metrics.minTouchHeight, rect.width * dioramaSize)
        let rawHeight = max(Theme.Metrics.minTouchHeight, rect.height * dioramaSize)
        let rawFrame = CGRect(
            x: imageOrigin.x + rect.midX * dioramaSize - rawWidth * 0.5, // layout
            y: imageOrigin.y + rect.midY * dioramaSize - rawHeight * 0.5, // layout
            width: rawWidth,
            height: rawHeight
        )
        let visibleFrame = rawFrame.intersection(clipRect)

        if !visibleFrame.isNull && visibleFrame.width >= 14 && visibleFrame.height >= 14 { // layout
            let isSelected = selected == object
            let isHighlighted = highlighted == object

            Button {
                onSelect?(object)
            } label: {
                ZStack {
                    RoundedRectangle(cornerRadius: Theme.Radius.small)
                        .fill(
                            isSelected
                                ? Theme.Palette.overlayBrass.opacity(Theme.Opacity.hotspotSelected)
                                : isHighlighted
                                    ? Theme.Palette.overlayBrass.opacity(Theme.Opacity.hotspotIdle)
                                    : Color.clear
                        )
                    RoundedRectangle(cornerRadius: Theme.Radius.small)
                        .stroke(
                            isSelected
                                ? Theme.Palette.overlayBrass
                                : isHighlighted
                                    ? Theme.Palette.borderBrass.opacity(Theme.Opacity.brassHairline)
                                    : Theme.Palette.overlayBrass.opacity(Theme.Opacity.hotspotIdle),
                            lineWidth: isSelected ? Theme.Stroke.brassFrame : Theme.Stroke.hairline
                        )
                }
                .frame(width: visibleFrame.width, height: visibleFrame.height)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .position(x: visibleFrame.midX, y: visibleFrame.midY)
            .accessibilityLabel("\(object.title). \(object.subtitle)")
            .accessibilityHint(hideHotspotsFromAccessibility ? "" : "Opens \(object.title)")
            .accessibilityIdentifier("office.object.\(object.rawValue)")
            .accessibilityHidden(hideHotspotsFromAccessibility)
        }
    }

    // MARK: Pan status & reset overlays

    private var panStatusBadge: some View {
        let isDragging = dragDelta != .zero
        return HStack(spacing: Theme.Spacing.s) {
            Image(systemName: isDragging ? "hand.draw.fill" : "hand.tap")
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Palette.overlayBrass)
                .accessibilityHidden(true)
            Text(isDragging ? "Panning office" : (hasPanned ? "Tap objects or pan" : "Hold & drag to pan"))
                .font(Theme.Typography.badge)
                .foregroundStyle(Theme.Palette.overlayText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, Theme.Spacing.m)
        .padding(.vertical, Theme.Spacing.s)
        .background(
            Theme.Palette.overlaySurface.opacity(Theme.Opacity.overlayGlass),
            in: RoundedRectangle(cornerRadius: Theme.Radius.small)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.small)
                .stroke(Theme.Palette.borderBrass.opacity(Theme.Opacity.brassHairline), lineWidth: Theme.Stroke.hairline)
        )
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var centerButton: some View {
        Button {
            withAnimation(.easeOut(duration: 0.2)) { // visual
                panOffset = .zero
            }
        } label: {
            HStack(spacing: Theme.Spacing.xs) {
                Image(systemName: "arrow.uturn.backward")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Palette.overlayBrass)
                    .accessibilityHidden(true)
                Text("Center")
                    .font(Theme.Typography.badge)
            }
            .foregroundStyle(Theme.Palette.overlayText)
            .padding(.horizontal, Theme.Spacing.m)
            .padding(.vertical, Theme.Spacing.s)
            .background(
                Theme.Palette.overlaySurface.opacity(Theme.Opacity.overlayGlass),
                in: RoundedRectangle(cornerRadius: Theme.Radius.small)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.small)
                    .stroke(Theme.Palette.borderBrass, lineWidth: Theme.Stroke.hairline)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Center office view")
    }

    // MARK: Gestures & geometry

    private func panGesture(restOffset: CGSize, maxX: CGFloat, maxY: CGFloat) -> some Gesture { // layout
        DragGesture(minimumDistance: 8)
            .updating($dragDelta) { value, state, _ in
                state = value.translation
            }
            .onEnded { value in
                let nextTotal = clampedOffset(
                    CGSize(
                        width: restOffset.width + panOffset.width + value.translation.width,
                        height: restOffset.height + panOffset.height + value.translation.height
                    ),
                    maxX: maxX,
                    maxY: maxY
                )
                panOffset = CGSize(
                    width: nextTotal.width - restOffset.width,
                    height: nextTotal.height - restOffset.height
                )
                hasPanned = true
            }
    }

    private func computeDioramaSize(for viewport: CGSize, isLandscape: Bool) -> CGFloat { // layout
        if isLandscape {
            return max(viewport.width * 0.66, viewport.height * 1.24) // layout
        } else {
            return min(max(viewport.width * 1.46, viewport.height * 0.56), viewport.width * 1.54) // layout
        }
    }

    private func clampedOffset(_ raw: CGSize, maxX: CGFloat, maxY: CGFloat) -> CGSize { // layout
        CGSize(
            width: min(maxX, max(-maxX, raw.width)),
            height: min(maxY, max(-maxY, raw.height))
        )
    }
}

/// Sheared live-telemetry view painted directly onto the pixel-art wall whiteboard (cash, debt, net worth, risk, firm values).
private struct WhiteboardTelemetryOverlay: View {
    let model: DashboardModel
    let dioramaSize: CGFloat // layout

    var body: some View {
        let boardWidth = 0.228 * dioramaSize // layout
        let boardHeight = 0.130 * dioramaSize // layout
        let firstTwo = Array(model.firms.prefix(2))
        let nextTwo = Array(model.firms.dropFirst(2).prefix(2))

        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            HStack(spacing: Theme.Spacing.xs) {
                Text("NW \(model.scoreText)")
                    .font(Theme.Typography.badge.monospacedDigit())
                    .fontWeight(.bold)
                    .foregroundStyle(model.score < 0 ? Theme.Palette.whiteboardAlert : Theme.Palette.whiteboardInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.35) // visual
                Spacer(minLength: Theme.Spacing.xs)
                Text("Risk \(model.heat)/\(model.indictHeat)")
                    .font(Theme.Typography.badge.monospacedDigit())
                    .fontWeight(.bold)
                    .foregroundStyle(Theme.Palette.whiteboardRiskColor(for: model.riskLevel))
                    .lineLimit(1)
                    .minimumScaleFactor(0.35) // visual
            }

            HStack(spacing: Theme.Spacing.s) {
                Text("C \(model.cashText)")
                    .font(Theme.Typography.badge.monospacedDigit())
                    .foregroundStyle(Theme.Palette.whiteboardInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.35) // visual
                Text("D \(model.debtText)")
                    .font(Theme.Typography.badge.monospacedDigit())
                    .foregroundStyle(model.debt > 0 ? Theme.Palette.whiteboardAlert : Theme.Palette.whiteboardInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.35) // visual
            }

            if !firstTwo.isEmpty {
                firmRow(firstTwo)
            }
            if !nextTwo.isEmpty {
                firmRow(nextTwo)
            }
        }
        .padding(.horizontal, Theme.Spacing.s)
        .padding(.vertical, Theme.Spacing.xs)
        .frame(width: boardWidth, height: boardHeight, alignment: .topLeading)
        .transformEffect(CGAffineTransform(a: 1, b: Theme.Metrics.whiteboardShear, c: 0, d: 1, tx: 0, ty: 0))
        .offset(
            x: 0.586 * dioramaSize, // layout
            y: 0.178 * dioramaSize // layout
        )
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func firmRow(_ firms: [FirmRowModel]) -> some View {
        HStack(spacing: Theme.Spacing.s) {
            ForEach(firms) { firm in
                Text("\(firmShortCode(firm.name)) \(firm.valueText)")
                    .font(Theme.Typography.badge.monospacedDigit())
                    .foregroundStyle(Theme.Palette.whiteboardInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.30) // visual
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func firmShortCode(_ name: String) -> String {
        let word = name.split(separator: " ").first.map(String.init) ?? name
        return String(word.prefix(4))
    }
}
