import Foundation

// How a language writes what is not a sentence: a day, a number with a
// fraction, another language's name.

extension Phrasebook {
    /// "25 June 1982", "25 iunie 1982": the day as it is given, whatever
    /// the Apple TV's own time zone is.
    public func longDay(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(date: .long, time: .omitted, locale: locale,
                                        timeZone: TimeZone(identifier: "UTC") ?? .gmt))
    }

    /// "6 May 2004", "6 mai 2004".
    public func shortDay(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted, locale: locale))
    }

    /// "2 January", "2 ianuarie": a day of the year that is now, where the
    /// device is.
    public func dayAndMonth(_ date: Date, calendar: Calendar = .current) -> String {
        date.formatted(Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).day().month(.wide))
    }

    /// "21:40", as this language writes an hour of the day, where the
    /// device is.
    public func hour(_ date: Date, in zone: TimeZone = .current) -> String {
        date.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: locale, timeZone: zone))
    }

    /// "Saturday 26 December", "Sâmbătă, 26 decembrie", and with its year
    /// for a day of another year than `now`'s ("Friday, 21 November
    /// 2025"): a day as a list's heading names it, where the device is,
    /// written as the language writes one.
    public func weekdayAndDay(_ date: Date, now: Date, calendar: Calendar = .current) -> String {
        var style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).weekday(.wide).day().month(.wide)
        if calendar.component(.year, from: date) != calendar.component(.year, from: now) { style = style.year() }
        let said = date.formatted(style)
        // A heading begins with a capital, in any language.
        return said.prefix(1).uppercased() + said.dropFirst()
    }

    /// "1.7" in English, "1,7" in Romanian.
    public func decimal(_ value: Double, places: Int = 1) -> String {
        String(format: "%.\(places)f", locale: locale, value)
    }

    /// "English", "Romanian" for "en", "ro"; "engleză", "română" in
    /// Romanian. Nil for a tag the system has no name for.
    public func languageName(of code: String) -> String? {
        guard let name = locale.localizedString(forIdentifier: code), name.lowercased() != code.lowercased() else { return nil }
        // A list of tracks begins each with a capital, in any language.
        return name.prefix(1).uppercased() + name.dropFirst()
    }
}
