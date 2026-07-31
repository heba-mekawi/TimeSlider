import SwiftUI

struct SettingsView: View {
    let state: AppState

    var body: some View {
        TabView {
            CitiesSettingsTab(state: state)
                .tabItem { Label("Cities", systemImage: "globe") }

            GeneralSettingsTab(state: state)
                .tabItem { Label("General", systemImage: "gearshape") }
        }
        .padding(14)
        .frame(width: 440, height: 500)
    }
}

// MARK: - Cities

/// Not private: the snapshot tooling hosts each tab's content directly, because
/// `cacheDisplay` can't capture SwiftUI text nested inside a `TabView`.
struct CitiesSettingsTab: View {
    let state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader("Your Cities", detail: "Drag to reorder")

            List {
                ForEach(state.zones) { entry in
                    ManagedZoneRow(
                        entry: entry,
                        isPinned: state.pinnedZoneID == entry.id,
                        canRemove: state.zones.count > 1,
                        onTogglePin: { state.togglePin(entry) },
                        onRemove: { withAnimation { state.remove(entry) } }
                    )
                    .listRowInsets(EdgeInsets(top: 2, leading: 4, bottom: 2, trailing: 4))
                }
                .onMove { state.move(from: $0, to: $1) }
            }
            .listStyle(.inset)
            .frame(height: 170)
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Color.primary.opacity(0.1), lineWidth: 1)
            )

            Text("Pin one city to show its time in the menu bar.")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)

            Divider().padding(.vertical, 2)

            SectionHeader("Add a City", detail: nil)
            CityPickerView(state: state, listHeight: 170)
        }
    }
}

/// A management row: unlike the popover's read-only row, the controls are always visible
/// because this is the surface whose whole job is editing.
private struct ManagedZoneRow: View {
    let entry: ZoneEntry
    let isPinned: Bool
    let canRemove: Bool
    let onTogglePin: () -> Void
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "line.3.horizontal")
                .font(.system(size: 9))
                .foregroundStyle(.tertiary)

            VStack(alignment: .leading, spacing: 0) {
                Text(entry.city)
                    .font(.system(size: 12, weight: .medium))
                Text(subtitle)
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 4)

            Button(action: onTogglePin) {
                Image(systemName: isPinned ? "pin.fill" : "pin")
                    .font(.system(size: 10))
                    .foregroundStyle(isPinned ? Color.accentColor : Color.secondary)
            }
            .buttonStyle(.borderless)
            .help(isPinned ? "Remove from menu bar" : "Show this city in the menu bar")

            Button(action: onRemove) {
                Image(systemName: "trash")
                    .font(.system(size: 10))
                    .foregroundStyle(canRemove ? Color.secondary : Color.secondary.opacity(0.3))
            }
            .buttonStyle(.borderless)
            .disabled(!canRemove)
            .help(canRemove ? "Remove city" : "Keep at least one city")
        }
        .padding(.vertical, 2)
    }

    private var subtitle: String {
        let offset = Formatters.offsetLabel(for: entry.timeZone ?? .gmt, at: Date())
        return entry.country.isEmpty ? offset : "\(entry.country) · \(offset)"
    }
}

// MARK: - General

struct GeneralSettingsTab: View {
    let state: AppState

    @State private var launchAtLogin = LaunchAtLogin.isEnabled

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                // Not "Time Slider" — that now reads as the app's own name.
                SectionHeader("Slider Steps", detail: nil)

                Picker("Drag in steps of", selection: stepSelection) {
                    ForEach(ScrubStep.allCases) { step in
                        Text(step.label).tag(step)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                Text("The slider spans your local day in \(state.scrubStep.label) stops — \(state.scrubStep.stopsPerDay) positions from midnight to midnight.")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                SectionHeader("Startup", detail: nil)

                Toggle("Launch TimeSlider at login", isOn: $launchAtLogin)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .font(.system(size: 12))

                if let error = state.launchAtLoginError {
                    Text(error)
                        .font(.system(size: 10))
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                SectionHeader("Keyboard", detail: nil)
                Text("With the slider focused, ← and → move it one step at a time.")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            HStack {
                Spacer()
                Button("Quit TimeSlider") { NSApplication.shared.terminate(nil) }
                    .controlSize(.small)
            }
        }
        .onChange(of: launchAtLogin) { _, newValue in
            state.launchAtLoginError = LaunchAtLogin.set(newValue)
            // If the OS refused, snap the switch back to the truth.
            let actual = LaunchAtLogin.isEnabled
            if actual != newValue { launchAtLogin = actual }
        }
        .onAppear { launchAtLogin = LaunchAtLogin.isEnabled }
    }

    private var stepSelection: Binding<ScrubStep> {
        Binding(get: { state.scrubStep }, set: { state.setScrubStep($0) })
    }
}

// MARK: - Shared

private struct SectionHeader: View {
    let title: String
    let detail: String?

    init(_ title: String, detail: String?) {
        self.title = title
        self.detail = detail
    }

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
            Spacer()
            if let detail {
                Text(detail)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
        }
    }
}
