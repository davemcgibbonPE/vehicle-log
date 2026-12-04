import Foundation
import SwiftData

/// A car, truck or other vehicle you drive.
@Model
final class Vehicle {
    var name: String = ""
    var make: String = ""
    var modelName: String = ""
    var year: Int = 0
    var licensePlate: String = ""
    /// The name your iPhone shows for this car's Bluetooth or CarPlay (e.g. "Toyota Camry").
    /// Used to work out which vehicle you're driving.
    var bluetoothName: String = ""
    /// Used when the app can't tell which car you're in.
    var isDefault: Bool = false
    /// Optional: always log this vehicle's trips with one category (e.g. a work truck = Business).
    var defaultCategoryRaw: String? = nil
    /// Odometer reading on January 1 (the IRS asks for this on your tax return).
    var odometerAtYearStart: Double? = nil
    var createdAt: Date = Date.now

    @Relationship(deleteRule: .nullify, inverse: \Trip.vehicle)
    var trips: [Trip]? = []

    init(name: String, make: String = "", modelName: String = "", year: Int = 0, licensePlate: String = "") {
        self.name = name
        self.make = make
        self.modelName = modelName
        self.year = year
        self.licensePlate = licensePlate
        self.createdAt = Date.now
    }

    var defaultCategory: TripCategory? {
        get { defaultCategoryRaw.flatMap { TripCategory(rawValue: $0) } }
        set { defaultCategoryRaw = newValue?.rawValue }
    }

    /// "2021 Toyota Camry"
    var makeModelYear: String {
        [year > 0 ? String(year) : "", make, modelName]
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty { return trimmed }
        return makeModelYear.isEmpty ? "Unnamed vehicle" : makeModelYear
    }
}
