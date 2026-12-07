// OfficeDioramaView: interactive 2:1 isometric pixel-art office diorama with hold-and-drag panning,
// crisp nearest-neighbor rendering, and 6 tappable object hotspots matching docs/plutocracy-art-brief.md.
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
}

/// Interactive pixel-art isometric office viewport. Supports both portrait and landscape orientations
/// with hold-and-drag panning so clipped wall/desk details (like the wall calendar) can be reached smoothly.
struct OfficeDioramaView: View {
    var selected: OfficeObject?
    var highlighted: OfficeObject?
    var focusObject: OfficeObject?
    var focusRequestID: Int = 0
    var showHints: Bool = true
    var interactive: Bool = true
    var onSelect: ((OfficeObject) -> Void)?

    @State private var panOffset: CGSize = .zero
    @GestureState private var dragDelta: CGSize = .zero
    @State private var hasPanned = false

    var body: some View {
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height
            let dioramaSize = computeDioramaSize(for: geo.size, isLandscape: isLandscape)
            let maxPanX = max(0, (dioramaSize - geo.size.width) * 0.5 + Theme.Spacing.xl)
            let maxPanY = max(0, (dioramaSize - geo.size.height) * 0.5 + Theme.Spacing.xl)
            let effectiveOffset = clampedOffset(
                CGSize(width: panOffset.width + dragDelta.width, height: panOffset.height + dragDelta.height),
                maxX: maxPanX,
                maxY: maxPanY
            )

            ZStack {
                Theme.Palette.dioramaCanvas

                ZStack {
                    Image(Theme.Art.officeTier2)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .frame(width: dioramaSize, height: dioramaSize)

                    if interactive {
                        ForEach(OfficeObject.allCases) { object in
                            hotspotButton(for: object, in: dioramaSize)
                        }
                    }
                }
                .frame(width: dioramaSize, height: dioramaSize)
                .offset(effectiveOffset)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
            .contentShape(Rectangle())
            .gesture(interactive ? panGesture(maxX: maxPanX, maxY: maxPanY) : nil)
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
                let desired = targetOffset(
                    for: target,
                    dioramaSize: dioramaSize,
                    maxX: maxPanX,
                    maxY: maxPanY
                )
                withAnimation(.easeInOut(duration: 0.25)) { // visual
                    panOffset = desired
                    hasPanned = true
                }
            }
        }
    }

    // MARK: Hotspot overlay

    private func hotspotButton(for object: OfficeObject, in dioramaSize: CGFloat) -> some View { // layout
        let rect = object.normalizedRect
        let boxWidth = max(Theme.Metrics.minTouchHeight, rect.width * dioramaSize)
        let boxHeight = max(Theme.Metrics.minTouchHeight, rect.height * dioramaSize)
        let isSelected = selected == object
        let isHighlighted = highlighted == object

        return Button {
            onSelect?(object)
        } label: {
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: Theme.Radius.small)
                    .fill(
                        isSelected
                            ? Theme.Palette.brass.opacity(Theme.Opacity.hotspotSelected)
                            : isHighlighted
                                ? Theme.Palette.brass.opacity(Theme.Opacity.hotspotIdle)
                                : Color.clear
                    )
                RoundedRectangle(cornerRadius: Theme.Radius.small)
                    .stroke(
                        isSelected
                            ? Theme.Palette.brass
                            : isHighlighted
                                ? Theme.Palette.borderBrass.opacity(Theme.Opacity.brassHairline)
                                : Theme.Palette.borderBrass.opacity(Theme.Opacity.hotspotIdle),
                        lineWidth: isSelected ? Theme.Stroke.brassFrame : Theme.Stroke.hairline
                    )
            }
            .frame(width: boxWidth, height: boxHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .position(x: rect.midX * dioramaSize, y: rect.midY * dioramaSize)
        .accessibilityLabel("\(object.title). \(object.subtitle)")
        .accessibilityHint("Inspects \(object.title)")
    }

    // MARK: Pan status & reset overlays

    private var panStatusBadge: some View {
        let isDragging = dragDelta != .zero
        return HStack(spacing: Theme.Spacing.s) {
            Image(systemName: isDragging ? "hand.draw.fill" : "hand.tap")
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Palette.brass)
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

    private func panGesture(maxX: CGFloat, maxY: CGFloat) -> some Gesture { // layout
        DragGesture(minimumDistance: 8)
            .updating($dragDelta) { value, state, _ in
                state = value.translation
            }
            .onEnded { value in
                let next = CGSize(
                    width: panOffset.width + value.translation.width,
                    height: panOffset.height + value.translation.height
                )
                panOffset = clampedOffset(next, maxX: maxX, maxY: maxY)
                hasPanned = true
            }
    }

    private func computeDioramaSize(for viewport: CGSize, isLandscape: Bool) -> CGFloat { // layout
        if isLandscape {
            return max(viewport.width * 0.92, viewport.height * 1.42) // layout
        } else {
            return max(viewport.width * 1.55, viewport.height * 0.78) // layout
        }
    }

    private func clampedOffset(_ raw: CGSize, maxX: CGFloat, maxY: CGFloat) -> CGSize { // layout
        CGSize(
            width: min(maxX, max(-maxX, raw.width)),
            height: min(maxY, max(-maxY, raw.height))
        )
    }

    private func targetOffset(for object: OfficeObject, dioramaSize: CGFloat, maxX: CGFloat, maxY: CGFloat) -> CGSize { // layout
        let rect = object.normalizedRect
        let raw = CGSize(
            width: (0.5 - rect.midX) * dioramaSize, // layout
            height: (0.5 - rect.midY) * dioramaSize // layout
        )
        return clampedOffset(raw, maxX: maxX, maxY: maxY)
    }
}
