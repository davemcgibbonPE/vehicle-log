import Foundation

/// All the app's settings, stored in UserDefaults (a small key/value store on the phone).
/// Screens use @AppStorage with the same keys, so changes show up everywhere.
enum AppSettings {
    enum Key {
        static let trackingEnabled = "trackingEnabled"
        static let driverName = "driverName"
        static let useWorkHoursRule = "useWorkHoursRule"
        static let workdays = "workdays"
        static let workStartHour = "workStartHour"
        static let workEndHour = "workEndHour"
        static let workHoursCategory = "workHoursCategory"
        static let otherHoursCategory = "otherHoursCategory"
        static let minimumTripMiles = "minimumTripMiles"
        static let stopMinutes = "stopMinutes"
        static let notifyAfterTrip = "notifyAfterTrip"
        static let useCustomRates = "useCustomRates"
        static let customBusinessRate = "customBusinessRate"
        static let customMedicalRate = "customMedicalRate"
        static let customCharityRate = "customCharityRate"
    }

    /// Default work days, using Apple's numbering: 1 = Sunday, 2 = Monday ... 7 = Saturday.
    static let defaultWorkdays = "2,3,4,5,6"

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            Key.trackingEnabled: false,
            Key.driverName: "",
            Key.useWorkHoursRule: true,
            Key.workdays: defaultWorkdays,
            Key.workStartHour: 8,
            Key.workEndHour: 18,
            Key.workHoursCategory: TripCategory.business.rawValue,
            Key.otherHoursCategory: TripCategory.personal.rawValue,
            Key.minimumTripMiles: 0.5,
            Key.stopMinutes: 3,
            Key.notifyAfterTrip: true,
            Key.useCustomRates: false,
            Key.customBusinessRate: 0.725,
            Key.customMedicalRate: 0.205,
            Key.customCharityRate: 0.14,
        ])
    }

    private static var store: UserDefaults { .standard }

    static var trackingEnabled: Bool {
        get { store.bool(forKey: Key.trackingEnabled) }
        set { store.set(newValue, forKey: Key.trackingEnabled) }
    }

    static var driverName: String { store.string(forKey: Key.driverName) ?? "" }
    static var useWorkHoursRule: Bool { store.bool(forKey: Key.useWorkHoursRule) }
    static var workdays: Set<Int> { parseWorkdays(store.string(forKey: Key.workdays) ?? defaultWorkdays) }
    static var workStartHour: Int { store.integer(forKey: Key.workStartHour) }
    static var workEndHour: Int { store.integer(forKey: Key.workEndHour) }

    static var workHoursCategory: TripCategory {
        TripCategory(rawValue: store.string(forKey: Key.workHoursCategory) ?? "") ?? .business
    }

    static var otherHoursCategory: TripCategory {
        TripCategory(rawValue: store.string(forKey: Key.otherHoursCategory) ?? "") ?? .personal
    }

    static var minimumTripMiles: Double { store.double(forKey: Key.minimumTripMiles) }
    static var stopMinutes: Int { max(1, store.integer(forKey: Key.stopMinutes)) }
    static var notifyAfterTrip: Bool { store.bool(forKey: Key.notifyAfterTrip) }
    static var useCustomRates: Bool { store.bool(forKey: Key.useCustomRates) }

    static var customRates: MileageRates {
        MileageRates(
            business: store.double(forKey: Key.customBusinessRate),
            medical: store.double(forKey: Key.customMedicalRate),
            charity: store.double(forKey: Key.customCharityRate)
        )
    }

    static func parseWorkdays(_ text: String) -> Set<Int> {
        Set(text.split(separator: ",").compactMap { Int($0) })
    }

    static func formatWorkdays(_ days: Set<Int>) -> String {
        days.sorted().map(String.init).joined(separator: ",")
    }
}
