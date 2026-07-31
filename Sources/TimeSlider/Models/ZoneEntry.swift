import Foundation

/// A city the user has added to the widget.
///
/// Identity is city *and* zone, not zone alone: several curated cities share one IANA
/// zone (Boston and New York are both `America/New_York`), and someone tracking a
/// colleague in Boston should see "Boston". So the same zone may appear twice under
/// different labels, and `ForEach` still gets stable unique ids.
struct ZoneEntry: Codable, Identifiable, Hashable {
    var id: String { "\(city)|\(timeZoneID)" }

    let timeZoneID: String
    let city: String
    let country: String

    /// `nil` when the identifier isn't something Foundation recognises — which can
    /// happen to persisted data after an OS timezone-database update drops a zone.
    var timeZone: TimeZone? { TimeZone(identifier: timeZoneID) }

    init(timeZoneID: String, city: String, country: String) {
        self.timeZoneID = timeZoneID
        self.city = city
        self.country = country
    }

    init(city: City) {
        self.init(timeZoneID: city.timeZoneID, city: city.name, country: city.country)
    }
}
