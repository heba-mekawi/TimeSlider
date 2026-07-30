import SwiftUI

/// Search-and-add city list. Lives in the Settings window, so it has no dismiss control
/// of its own — closing the window is the way out.
struct CityPickerView: View {
    let state: AppState
    let listHeight: CGFloat

    @State private var query = ""
    @FocusState private var isSearchFocused: Bool

    private var results: [City] {
        Array(CityCatalog.search(query).prefix(60))
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)

                TextField("Search cities or countries", text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .focused($isSearchFocused)
                    .onSubmit(addTopResult)

                // Clears the query; dismissing is the header's back button, so this
                // doesn't have to mean two things at once.
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Clear search")
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Color.primary.opacity(0.06))
            )

            ScrollView {
                LazyVStack(spacing: 1) {
                    ForEach(results) { city in
                        CityPickerRow(
                            city: city,
                            isAdded: state.contains(city),
                            onAdd: { state.add(city) }
                        )
                    }
                    if results.isEmpty {
                        Text("No cities match \u{201C}\(query)\u{201D}")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 16)
                    }
                }
            }
            .frame(height: listHeight)
        }
        .onAppear { isSearchFocused = true }
    }

    private func addTopResult() {
        guard let first = results.first(where: { !state.contains($0) }) else { return }
        state.add(first)
        query = ""
    }
}

private struct CityPickerRow: View {
    let city: City
    let isAdded: Bool
    let onAdd: () -> Void

    @State private var isHovering = false

    private var offsetLabel: String {
        guard let timeZone = TimeZone(identifier: city.timeZoneID) else { return "" }
        return Formatters.offsetLabel(for: timeZone, at: Date())
    }

    var body: some View {
        Button(action: onAdd) {
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(city.name)
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(1)
                    if !city.country.isEmpty {
                        Text(city.country)
                            .font(.system(size: 9))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 4)
                Text(offsetLabel)
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
                Image(systemName: isAdded ? "checkmark" : "plus")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(isAdded ? Color.secondary : Color.accentColor)
                    .frame(width: 12)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color.primary.opacity(isHovering && !isAdded ? 0.07 : 0))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isAdded)
        .onHover { isHovering = $0 }
    }
}
