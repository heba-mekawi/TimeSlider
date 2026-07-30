import Foundation

/// One searchable entry in the city picker.
///
/// Identity is name + zone, since the catalog deliberately lists several cities that
/// share a zone (Boston and New York, Beijing and Shanghai).
struct City: Identifiable, Hashable {
    var id: String { "\(name)|\(timeZoneID)" }
    let name: String
    let country: String
    let timeZoneID: String
}

/// The searchable set of cities.
///
/// Foundation exposes no timezone-to-country mapping, so the nice labels come from a
/// curated list. Anything not curated is still reachable: `search` falls back to the
/// full IANA database and derives a city name from the identifier, so the picker can
/// never be a dead end — an omission just costs you a country label.
enum CityCatalog {
    /// Curated first, because these are the ones people actually search for.
    static let curated: [City] = validated(rawCurated)

    /// Alphabetical, for the empty-query state — the raw array is grouped by continent,
    /// which reads as random when you're just scrolling.
    static let curatedAlphabetical: [City] = curated.sorted { $0.name < $1.name }

    static func search(_ query: String) -> [City] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return curatedAlphabetical }

        let needle = fold(trimmed)
        let curatedMatches = curated
            .compactMap { city -> (City, Int)? in
                guard let rank = rank(city, needle: needle) else { return nil }
                return (city, rank)
            }
            .sorted { lhs, rhs in
                lhs.1 == rhs.1 ? lhs.0.name < rhs.0.name : lhs.1 < rhs.1
            }
            .map(\.0)

        let curatedIDs = Set(curated.map(\.timeZoneID))
        let fallbackMatches = fallback
            .filter { !curatedIDs.contains($0.timeZoneID) && rank($0, needle: needle) != nil }
            .sorted { $0.name < $1.name }

        return curatedMatches + fallbackMatches
    }

    static func city(forTimeZoneID id: String) -> City? {
        curated.first { $0.timeZoneID == id } ?? fallback.first { $0.timeZoneID == id }
    }

    /// Every zone Foundation knows about, with a city name derived from the last
    /// path component: `Europe/Isle_of_Man` -> `Isle of Man`.
    private static let fallback: [City] = TimeZone.knownTimeZoneIdentifiers
        .map { identifier in
            let leaf = identifier.split(separator: "/").last.map(String.init) ?? identifier
            let name = leaf.replacingOccurrences(of: "_", with: " ")
            let region = identifier.split(separator: "/").first.map(String.init) ?? ""
            return City(name: name, country: region.replacingOccurrences(of: "_", with: " "),
                        timeZoneID: identifier)
        }
        .sorted { $0.name < $1.name }

    /// Lower rank sorts first: a prefix hit on the city beats a hit buried in the
    /// country name, so typing "ind" surfaces Indianapolis before every city in India.
    private static func rank(_ city: City, needle: String) -> Int? {
        let name = fold(city.name)
        let country = fold(city.country)
        if name.hasPrefix(needle) { return 0 }
        if country.hasPrefix(needle) { return 1 }
        if name.contains(needle) { return 2 }
        if country.contains(needle) { return 3 }
        if fold(city.timeZoneID).contains(needle) { return 4 }
        return nil
    }

    private static func fold(_ string: String) -> String {
        string.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
    }

    /// Drops entries the running OS can't resolve, so a typo in the list below shows
    /// up as a missing row here rather than an inert row in the widget.
    private static func validated(_ cities: [City]) -> [City] {
        cities.filter { TimeZone(identifier: $0.timeZoneID) != nil }
    }

    private static let rawCurated: [City] = [
        // Africa
        City(name: "Cairo", country: "Egypt", timeZoneID: "Africa/Cairo"),
        City(name: "Alexandria", country: "Egypt", timeZoneID: "Africa/Cairo"),
        City(name: "Lagos", country: "Nigeria", timeZoneID: "Africa/Lagos"),
        City(name: "Nairobi", country: "Kenya", timeZoneID: "Africa/Nairobi"),
        City(name: "Johannesburg", country: "South Africa", timeZoneID: "Africa/Johannesburg"),
        City(name: "Cape Town", country: "South Africa", timeZoneID: "Africa/Johannesburg"),
        City(name: "Casablanca", country: "Morocco", timeZoneID: "Africa/Casablanca"),
        City(name: "Algiers", country: "Algeria", timeZoneID: "Africa/Algiers"),
        City(name: "Tunis", country: "Tunisia", timeZoneID: "Africa/Tunis"),
        City(name: "Tripoli", country: "Libya", timeZoneID: "Africa/Tripoli"),
        City(name: "Khartoum", country: "Sudan", timeZoneID: "Africa/Khartoum"),
        City(name: "Addis Ababa", country: "Ethiopia", timeZoneID: "Africa/Addis_Ababa"),
        City(name: "Accra", country: "Ghana", timeZoneID: "Africa/Accra"),
        City(name: "Dakar", country: "Senegal", timeZoneID: "Africa/Dakar"),
        City(name: "Kinshasa", country: "DR Congo", timeZoneID: "Africa/Kinshasa"),
        City(name: "Luanda", country: "Angola", timeZoneID: "Africa/Luanda"),
        City(name: "Dar es Salaam", country: "Tanzania", timeZoneID: "Africa/Dar_es_Salaam"),
        City(name: "Kampala", country: "Uganda", timeZoneID: "Africa/Kampala"),
        City(name: "Harare", country: "Zimbabwe", timeZoneID: "Africa/Harare"),
        City(name: "Abidjan", country: "Ivory Coast", timeZoneID: "Africa/Abidjan"),

        // Americas — North
        City(name: "New York", country: "United States", timeZoneID: "America/New_York"),
        City(name: "Washington DC", country: "United States", timeZoneID: "America/New_York"),
        City(name: "Boston", country: "United States", timeZoneID: "America/New_York"),
        City(name: "Miami", country: "United States", timeZoneID: "America/New_York"),
        City(name: "Atlanta", country: "United States", timeZoneID: "America/New_York"),
        City(name: "Detroit", country: "United States", timeZoneID: "America/Detroit"),
        City(name: "Chicago", country: "United States", timeZoneID: "America/Chicago"),
        City(name: "Houston", country: "United States", timeZoneID: "America/Chicago"),
        City(name: "Dallas", country: "United States", timeZoneID: "America/Chicago"),
        City(name: "Minneapolis", country: "United States", timeZoneID: "America/Chicago"),
        City(name: "Denver", country: "United States", timeZoneID: "America/Denver"),
        City(name: "Phoenix", country: "United States", timeZoneID: "America/Phoenix"),
        City(name: "Los Angeles", country: "United States", timeZoneID: "America/Los_Angeles"),
        City(name: "San Francisco", country: "United States", timeZoneID: "America/Los_Angeles"),
        City(name: "Seattle", country: "United States", timeZoneID: "America/Los_Angeles"),
        City(name: "San Diego", country: "United States", timeZoneID: "America/Los_Angeles"),
        City(name: "Las Vegas", country: "United States", timeZoneID: "America/Los_Angeles"),
        City(name: "Anchorage", country: "United States", timeZoneID: "America/Anchorage"),
        City(name: "Honolulu", country: "United States", timeZoneID: "Pacific/Honolulu"),
        City(name: "Toronto", country: "Canada", timeZoneID: "America/Toronto"),
        City(name: "Montreal", country: "Canada", timeZoneID: "America/Toronto"),
        City(name: "Ottawa", country: "Canada", timeZoneID: "America/Toronto"),
        City(name: "Vancouver", country: "Canada", timeZoneID: "America/Vancouver"),
        City(name: "Calgary", country: "Canada", timeZoneID: "America/Edmonton"),
        City(name: "Winnipeg", country: "Canada", timeZoneID: "America/Winnipeg"),
        City(name: "Halifax", country: "Canada", timeZoneID: "America/Halifax"),
        City(name: "St. John's", country: "Canada", timeZoneID: "America/St_Johns"),
        City(name: "Mexico City", country: "Mexico", timeZoneID: "America/Mexico_City"),
        City(name: "Guadalajara", country: "Mexico", timeZoneID: "America/Mexico_City"),
        City(name: "Monterrey", country: "Mexico", timeZoneID: "America/Monterrey"),
        City(name: "Tijuana", country: "Mexico", timeZoneID: "America/Tijuana"),
        City(name: "Havana", country: "Cuba", timeZoneID: "America/Havana"),
        City(name: "Panama City", country: "Panama", timeZoneID: "America/Panama"),
        City(name: "Guatemala City", country: "Guatemala", timeZoneID: "America/Guatemala"),
        City(name: "San José", country: "Costa Rica", timeZoneID: "America/Costa_Rica"),
        City(name: "Kingston", country: "Jamaica", timeZoneID: "America/Jamaica"),
        City(name: "San Juan", country: "Puerto Rico", timeZoneID: "America/Puerto_Rico"),

        // Americas — South
        City(name: "São Paulo", country: "Brazil", timeZoneID: "America/Sao_Paulo"),
        City(name: "Rio de Janeiro", country: "Brazil", timeZoneID: "America/Sao_Paulo"),
        City(name: "Brasília", country: "Brazil", timeZoneID: "America/Sao_Paulo"),
        City(name: "Manaus", country: "Brazil", timeZoneID: "America/Manaus"),
        City(name: "Buenos Aires", country: "Argentina", timeZoneID: "America/Argentina/Buenos_Aires"),
        City(name: "Santiago", country: "Chile", timeZoneID: "America/Santiago"),
        City(name: "Lima", country: "Peru", timeZoneID: "America/Lima"),
        City(name: "Bogotá", country: "Colombia", timeZoneID: "America/Bogota"),
        City(name: "Caracas", country: "Venezuela", timeZoneID: "America/Caracas"),
        City(name: "Quito", country: "Ecuador", timeZoneID: "America/Guayaquil"),
        City(name: "La Paz", country: "Bolivia", timeZoneID: "America/La_Paz"),
        City(name: "Montevideo", country: "Uruguay", timeZoneID: "America/Montevideo"),
        City(name: "Asunción", country: "Paraguay", timeZoneID: "America/Asuncion"),

        // Europe
        City(name: "London", country: "United Kingdom", timeZoneID: "Europe/London"),
        City(name: "Manchester", country: "United Kingdom", timeZoneID: "Europe/London"),
        City(name: "Edinburgh", country: "United Kingdom", timeZoneID: "Europe/London"),
        City(name: "Dublin", country: "Ireland", timeZoneID: "Europe/Dublin"),
        City(name: "Lisbon", country: "Portugal", timeZoneID: "Europe/Lisbon"),
        City(name: "Madrid", country: "Spain", timeZoneID: "Europe/Madrid"),
        City(name: "Barcelona", country: "Spain", timeZoneID: "Europe/Madrid"),
        City(name: "Paris", country: "France", timeZoneID: "Europe/Paris"),
        City(name: "Brussels", country: "Belgium", timeZoneID: "Europe/Brussels"),
        City(name: "Amsterdam", country: "Netherlands", timeZoneID: "Europe/Amsterdam"),
        City(name: "Luxembourg", country: "Luxembourg", timeZoneID: "Europe/Luxembourg"),
        City(name: "Berlin", country: "Germany", timeZoneID: "Europe/Berlin"),
        City(name: "Munich", country: "Germany", timeZoneID: "Europe/Berlin"),
        City(name: "Frankfurt", country: "Germany", timeZoneID: "Europe/Berlin"),
        City(name: "Hamburg", country: "Germany", timeZoneID: "Europe/Berlin"),
        City(name: "Zurich", country: "Switzerland", timeZoneID: "Europe/Zurich"),
        City(name: "Geneva", country: "Switzerland", timeZoneID: "Europe/Zurich"),
        City(name: "Vienna", country: "Austria", timeZoneID: "Europe/Vienna"),
        City(name: "Rome", country: "Italy", timeZoneID: "Europe/Rome"),
        City(name: "Milan", country: "Italy", timeZoneID: "Europe/Rome"),
        City(name: "Copenhagen", country: "Denmark", timeZoneID: "Europe/Copenhagen"),
        City(name: "Oslo", country: "Norway", timeZoneID: "Europe/Oslo"),
        City(name: "Stockholm", country: "Sweden", timeZoneID: "Europe/Stockholm"),
        City(name: "Helsinki", country: "Finland", timeZoneID: "Europe/Helsinki"),
        City(name: "Reykjavík", country: "Iceland", timeZoneID: "Atlantic/Reykjavik"),
        City(name: "Warsaw", country: "Poland", timeZoneID: "Europe/Warsaw"),
        City(name: "Prague", country: "Czechia", timeZoneID: "Europe/Prague"),
        City(name: "Budapest", country: "Hungary", timeZoneID: "Europe/Budapest"),
        City(name: "Bratislava", country: "Slovakia", timeZoneID: "Europe/Bratislava"),
        City(name: "Ljubljana", country: "Slovenia", timeZoneID: "Europe/Ljubljana"),
        City(name: "Zagreb", country: "Croatia", timeZoneID: "Europe/Zagreb"),
        City(name: "Belgrade", country: "Serbia", timeZoneID: "Europe/Belgrade"),
        City(name: "Sarajevo", country: "Bosnia and Herzegovina", timeZoneID: "Europe/Sarajevo"),
        City(name: "Bucharest", country: "Romania", timeZoneID: "Europe/Bucharest"),
        City(name: "Sofia", country: "Bulgaria", timeZoneID: "Europe/Sofia"),
        City(name: "Athens", country: "Greece", timeZoneID: "Europe/Athens"),
        City(name: "Istanbul", country: "Türkiye", timeZoneID: "Europe/Istanbul"),
        City(name: "Ankara", country: "Türkiye", timeZoneID: "Europe/Istanbul"),
        City(name: "Kyiv", country: "Ukraine", timeZoneID: "Europe/Kyiv"),
        City(name: "Minsk", country: "Belarus", timeZoneID: "Europe/Minsk"),
        City(name: "Vilnius", country: "Lithuania", timeZoneID: "Europe/Vilnius"),
        City(name: "Riga", country: "Latvia", timeZoneID: "Europe/Riga"),
        City(name: "Tallinn", country: "Estonia", timeZoneID: "Europe/Tallinn"),
        City(name: "Moscow", country: "Russia", timeZoneID: "Europe/Moscow"),
        City(name: "Saint Petersburg", country: "Russia", timeZoneID: "Europe/Moscow"),
        City(name: "Yekaterinburg", country: "Russia", timeZoneID: "Asia/Yekaterinburg"),
        City(name: "Novosibirsk", country: "Russia", timeZoneID: "Asia/Novosibirsk"),
        City(name: "Vladivostok", country: "Russia", timeZoneID: "Asia/Vladivostok"),
        City(name: "Malta", country: "Malta", timeZoneID: "Europe/Malta"),
        City(name: "Nicosia", country: "Cyprus", timeZoneID: "Asia/Nicosia"),

        // Middle East
        City(name: "Dubai", country: "United Arab Emirates", timeZoneID: "Asia/Dubai"),
        City(name: "Abu Dhabi", country: "United Arab Emirates", timeZoneID: "Asia/Dubai"),
        City(name: "Riyadh", country: "Saudi Arabia", timeZoneID: "Asia/Riyadh"),
        City(name: "Jeddah", country: "Saudi Arabia", timeZoneID: "Asia/Riyadh"),
        City(name: "Doha", country: "Qatar", timeZoneID: "Asia/Qatar"),
        City(name: "Kuwait City", country: "Kuwait", timeZoneID: "Asia/Kuwait"),
        City(name: "Manama", country: "Bahrain", timeZoneID: "Asia/Bahrain"),
        City(name: "Muscat", country: "Oman", timeZoneID: "Asia/Muscat"),
        City(name: "Amman", country: "Jordan", timeZoneID: "Asia/Amman"),
        City(name: "Beirut", country: "Lebanon", timeZoneID: "Asia/Beirut"),
        City(name: "Damascus", country: "Syria", timeZoneID: "Asia/Damascus"),
        City(name: "Baghdad", country: "Iraq", timeZoneID: "Asia/Baghdad"),
        City(name: "Tehran", country: "Iran", timeZoneID: "Asia/Tehran"),
        City(name: "Jerusalem", country: "Israel", timeZoneID: "Asia/Jerusalem"),
        City(name: "Tel Aviv", country: "Israel", timeZoneID: "Asia/Jerusalem"),
        City(name: "Sanaa", country: "Yemen", timeZoneID: "Asia/Aden"),

        // Asia — South & Central
        City(name: "Karachi", country: "Pakistan", timeZoneID: "Asia/Karachi"),
        City(name: "Lahore", country: "Pakistan", timeZoneID: "Asia/Karachi"),
        City(name: "Islamabad", country: "Pakistan", timeZoneID: "Asia/Karachi"),
        City(name: "Mumbai", country: "India", timeZoneID: "Asia/Kolkata"),
        City(name: "Delhi", country: "India", timeZoneID: "Asia/Kolkata"),
        City(name: "Bengaluru", country: "India", timeZoneID: "Asia/Kolkata"),
        City(name: "Hyderabad", country: "India", timeZoneID: "Asia/Kolkata"),
        City(name: "Chennai", country: "India", timeZoneID: "Asia/Kolkata"),
        City(name: "Kolkata", country: "India", timeZoneID: "Asia/Kolkata"),
        City(name: "Colombo", country: "Sri Lanka", timeZoneID: "Asia/Colombo"),
        City(name: "Dhaka", country: "Bangladesh", timeZoneID: "Asia/Dhaka"),
        City(name: "Kathmandu", country: "Nepal", timeZoneID: "Asia/Kathmandu"),
        City(name: "Kabul", country: "Afghanistan", timeZoneID: "Asia/Kabul"),
        City(name: "Tashkent", country: "Uzbekistan", timeZoneID: "Asia/Tashkent"),
        City(name: "Almaty", country: "Kazakhstan", timeZoneID: "Asia/Almaty"),
        City(name: "Baku", country: "Azerbaijan", timeZoneID: "Asia/Baku"),
        City(name: "Tbilisi", country: "Georgia", timeZoneID: "Asia/Tbilisi"),
        City(name: "Yerevan", country: "Armenia", timeZoneID: "Asia/Yerevan"),

        // Asia — East & Southeast
        City(name: "Bangkok", country: "Thailand", timeZoneID: "Asia/Bangkok"),
        City(name: "Hanoi", country: "Vietnam", timeZoneID: "Asia/Ho_Chi_Minh"),
        City(name: "Ho Chi Minh City", country: "Vietnam", timeZoneID: "Asia/Ho_Chi_Minh"),
        City(name: "Phnom Penh", country: "Cambodia", timeZoneID: "Asia/Phnom_Penh"),
        City(name: "Yangon", country: "Myanmar", timeZoneID: "Asia/Yangon"),
        City(name: "Kuala Lumpur", country: "Malaysia", timeZoneID: "Asia/Kuala_Lumpur"),
        City(name: "Singapore", country: "Singapore", timeZoneID: "Asia/Singapore"),
        City(name: "Jakarta", country: "Indonesia", timeZoneID: "Asia/Jakarta"),
        City(name: "Bali", country: "Indonesia", timeZoneID: "Asia/Makassar"),
        City(name: "Manila", country: "Philippines", timeZoneID: "Asia/Manila"),
        City(name: "Hong Kong", country: "Hong Kong", timeZoneID: "Asia/Hong_Kong"),
        City(name: "Macau", country: "Macau", timeZoneID: "Asia/Macau"),
        City(name: "Taipei", country: "Taiwan", timeZoneID: "Asia/Taipei"),
        City(name: "Shanghai", country: "China", timeZoneID: "Asia/Shanghai"),
        City(name: "Beijing", country: "China", timeZoneID: "Asia/Shanghai"),
        City(name: "Shenzhen", country: "China", timeZoneID: "Asia/Shanghai"),
        City(name: "Guangzhou", country: "China", timeZoneID: "Asia/Shanghai"),
        City(name: "Seoul", country: "South Korea", timeZoneID: "Asia/Seoul"),
        City(name: "Tokyo", country: "Japan", timeZoneID: "Asia/Tokyo"),
        City(name: "Osaka", country: "Japan", timeZoneID: "Asia/Tokyo"),
        City(name: "Ulaanbaatar", country: "Mongolia", timeZoneID: "Asia/Ulaanbaatar"),

        // Oceania
        City(name: "Sydney", country: "Australia", timeZoneID: "Australia/Sydney"),
        City(name: "Melbourne", country: "Australia", timeZoneID: "Australia/Melbourne"),
        City(name: "Canberra", country: "Australia", timeZoneID: "Australia/Sydney"),
        City(name: "Brisbane", country: "Australia", timeZoneID: "Australia/Brisbane"),
        City(name: "Adelaide", country: "Australia", timeZoneID: "Australia/Adelaide"),
        City(name: "Perth", country: "Australia", timeZoneID: "Australia/Perth"),
        City(name: "Darwin", country: "Australia", timeZoneID: "Australia/Darwin"),
        City(name: "Hobart", country: "Australia", timeZoneID: "Australia/Hobart"),
        City(name: "Auckland", country: "New Zealand", timeZoneID: "Pacific/Auckland"),
        City(name: "Wellington", country: "New Zealand", timeZoneID: "Pacific/Auckland"),
        City(name: "Suva", country: "Fiji", timeZoneID: "Pacific/Fiji"),
        City(name: "Port Moresby", country: "Papua New Guinea", timeZoneID: "Pacific/Port_Moresby"),
        City(name: "Guam", country: "Guam", timeZoneID: "Pacific/Guam"),
        City(name: "Apia", country: "Samoa", timeZoneID: "Pacific/Apia"),

        // Reference
        City(name: "UTC", country: "Coordinated Universal Time", timeZoneID: "UTC"),
    ]
}
