//
//  Date+FoundationExtensions.swift
//
//  Created by Grant Brooks Goodman.
//  Copyright © NEOTechnica Corporation. All rights reserved.
//

/* Native */
import Foundation

public extension Date {
    // MARK: - Types

    /// The length of a localized weekday symbol string.
    enum WeekdaySymbolLength {
        case full
        case short
        case veryShort
    }

    // MARK: - Properties

    /// The date normalized to noon, suitable for day-level
    /// comparisons.
    var comparator: Date {
        @Dependency(\.currentCalendar) var calendar: Calendar
        return calendar.date(
            bySettingHour: 12,
            minute: 00,
            second: 00,
            of: calendar.startOfDay(for: self)
        )!
    }

    /// A short display string: a time for today, "Yesterday",
    /// a weekday name for the past week, or a short date otherwise.
    var formattedShortString: String {
        @Dependency(\.currentCalendar) var calendar: Calendar
        @Dependency(\.formattedShortStringDateFormatter) var dateFormatter: DateFormatter

        let currentDate = Date.now
        let distance = currentDate.distance(to: self)

        if calendar.isDateInToday(self) {
            return DateFormatter.localizedString(
                from: self,
                dateStyle: .none,
                timeStyle: .short
            )
        } else if calendar.isDateInYesterday(self) {
            return Localized(SubsystemStringKey.yesterday).wrappedValue
        } else if calendar.isDate(
            self,
            equalTo: currentDate,
            toGranularity: .weekOfYear
        ) || distance >= -604_800 {
            return weekdayString()
        }

        return dateFormatter.string(from: self)
    }

    // MARK: - Methods

    /// Returns a localized string describing the time elapsed since
    /// this date, such as "3 hours" or "2 days".
    func elapsedString(
        style: DateComponentsFormatter.UnitsStyle = .abbreviated,
        granularity: [Calendar.LocalizableComponent] = Calendar.LocalizableComponent.allCases
    ) -> String? {
        @Dependency(\.systemLocalizedCalendar) var calendar: Calendar

        let currentDate = Date.now
        guard currentDate > self else { return nil }

        let components = granularity.map(\.asComponent)
        let dateComponents = calendar.dateComponents(
            Set(components),
            from: self,
            to: currentDate
        )

        var elapsedMap = DateComponents()
        for component in components {
            guard let value = dateComponents.value(for: component),
                  value > 0 else { continue }
            elapsedMap.setValue(
                value,
                for: component
            )
        }

        func string(
            _ component: Calendar.LocalizableComponent
        ) -> String? {
            calendar.localizedString(
                for: component,
                plural: true,
                style: style
            )
        }

        if let years = elapsedMap.year,
           let component = string(.year) {
            return "\(years) \(component)"
        } else if let months = elapsedMap.month,
                  let component = string(.month) {
            return "\(months) \(component)"
        } else if let weeks = elapsedMap.weekOfMonth,
                  let component = string(.week) {
            return "\(weeks) \(component)"
        } else if let days = elapsedMap.day,
                  let component = string(.day) {
            return "\(days) \(component)"
        } else if let hours = elapsedMap.hour,
                  let component = string(.hour) {
            return "\(hours) \(component)"
        } else if let minutes = elapsedMap.minute,
                  let component = string(.minute) {
            return "\(minutes) \(component)"
        } else if let seconds = elapsedMap.second,
                  let component = string(.second) {
            return "\(seconds) \(component)"
        }

        return nil
    }

    /// Returns the number of milliseconds between this date and
    /// the given date.
    func milliseconds(from date: Date) -> Int {
        Int(timeIntervalSince(date) * 1000)
    }

    /// Returns the number of seconds between this date and the
    /// given date.
    func seconds(from date: Date) -> Int {
        @Dependency(\.currentCalendar) var calendar: Calendar
        return calendar.dateComponents(
            [.second],
            from: date,
            to: self
        ).second ?? 0
    }

    /// Returns the localized weekday name for this date.
    func weekdayString(
        _ length: WeekdaySymbolLength = .full,
        standalone: Bool = false
    ) -> String {
        @Dependency(\.systemLocalizedCalendar) var calendar: Calendar
        let symbols: [String] = switch length {
        case .full:
            standalone ? calendar.standaloneWeekdaySymbols : calendar.weekdaySymbols
        case .short:
            standalone ? calendar.shortStandaloneWeekdaySymbols : calendar.shortWeekdaySymbols
        case .veryShort:
            standalone ? calendar.veryShortStandaloneWeekdaySymbols : calendar.veryShortWeekdaySymbols
        }

        let dayPosition = calendar.component(
            .weekday,
            from: self
        ) - 1

        return symbols.itemAt(dayPosition) ?? .init()
    }
}

// swiftlint:disable:next type_name
private enum FormattedShortStringDateFormatterDependency: DependencyKey {
    static func resolve(_: DependencyValues) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = RuntimeStorage.languageCode == "en" ? .current : .init(languageCode: .init(RuntimeStorage.languageCode))
        formatter.dateStyle = .short
        return formatter
    }
}

private extension DependencyValues {
    var formattedShortStringDateFormatter: DateFormatter {
        get { self[FormattedShortStringDateFormatterDependency.self] }
        set { self[FormattedShortStringDateFormatterDependency.self] = newValue }
    }
}
