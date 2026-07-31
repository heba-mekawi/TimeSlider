import SwiftUI

/// One city in the popover: name, the scrubbed time there, and how far off "today" it is.
///
/// Read-only by design — editing happens in Settings, so there are no hover controls and
/// no hover highlight to imply any.
struct ZoneRowView: View {
    let entry: ZoneEntry
    let date: Date
    let referenceTimeZone: TimeZone
    let isPinned: Bool

    private var timeZone: TimeZone { entry.timeZone ?? .gmt }

    private var isDaytime: Bool { Formatters.isDaytime(date, in: timeZone) }

    private var dayOffsetLabel: String? {
        Formatters.dayOffsetLabel(
            Formatters.dayOffset(of: date, in: timeZone, reference: referenceTimeZone)
        )
    }

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: isDaytime ? "sun.max.fill" : "moon.fill")
                .font(.system(size: 12))
                .foregroundStyle(isDaytime ? Color.orange.opacity(0.9) : Color.indigo.opacity(0.85))
                .frame(width: 16)

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    Text(entry.city)
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                    if isPinned {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 8))
                            .foregroundStyle(.secondary)
                    }
                }
                Text(subtitle)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 6)

            VStack(alignment: .trailing, spacing: 1) {
                Text(Formatters.time(date, in: timeZone))
                    .font(.system(size: 16, weight: .semibold))
                    .monospacedDigit()
                if let dayOffsetLabel {
                    Text(dayOffsetLabel)
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(.orange)
                } else {
                    Text(Formatters.day(date, in: timeZone))
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 5)
        .padding(.horizontal, 4)
    }

    private var subtitle: String {
        let offset = Formatters.offsetLabel(for: timeZone, at: date)
        return entry.country.isEmpty ? offset : "\(entry.country) · \(offset)"
    }
}
