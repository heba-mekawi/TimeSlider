import Combine
import SwiftUI

/// The menu bar popover: glanceable and read-only apart from the slider.
///
/// Adding, removing, reordering and pinning all live in Settings instead. Keeping this
/// surface to "read the times, drag the slider" is what stops it from becoming a
/// cramped editor.
struct PopoverRootView: View {
    let state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            zoneList
            TimeScrubberView(state: state)
        }
        .padding(12)
        // 360 rather than 340: at 340 a long country plus a five-character time
        // ("United Kingdom · GMT+1" next to "11:40 AM") truncates the offset away.
        .frame(width: 360)
        .background(.ultraThinMaterial)
        .ticking { state.tick() }
    }

    private var header: some View {
        HStack(spacing: 6) {
            Image(systemName: "globe")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)

            Text("Time Slider")
                .font(.system(size: 13, weight: .semibold))

            Spacer()

            Button {
                SettingsWindowController.shared.show()
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 12, weight: .medium))
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .help("Settings — add, remove or reorder cities")
        }
    }

    /// Plain `ForEach`, not a `List`: nothing here is selectable or draggable any more,
    /// and a List would only add scroll chrome and inset padding to fight. Scrolls only
    /// once the list is long enough to make the popover unwieldy.
    private var zoneList: some View {
        ScrollView {
            VStack(spacing: 1) {
                ForEach(state.zones) { entry in
                    ZoneRowView(
                        entry: entry,
                        date: state.displayDate,
                        referenceTimeZone: state.referenceTimeZone,
                        isPinned: state.pinnedZoneID == entry.id
                    )
                }
            }
        }
        .frame(height: CGFloat(min(state.zones.count, Self.maxVisibleRows)) * Self.rowHeight)
        .scrollDisabled(state.zones.count <= Self.maxVisibleRows)
    }

    private static let maxVisibleRows = 8
    private static let rowHeight: CGFloat = 41
}

/// Drives a 1-second clock for whatever view it's attached to.
///
/// A `Timer` publisher rather than a timer owned by `AppState`: it only fires while a
/// view that needs it is on screen, and it stays main-actor bound without ceremony.
private struct TickingModifier: ViewModifier {
    let onTick: () -> Void

    func body(content: Content) -> some View {
        content.onReceive(
            Timer.publish(every: 1, tolerance: 0.2, on: .main, in: .common).autoconnect()
        ) { _ in
            onTick()
        }
    }
}

extension View {
    func ticking(_ onTick: @escaping () -> Void) -> some View {
        modifier(TickingModifier(onTick: onTick))
    }
}
