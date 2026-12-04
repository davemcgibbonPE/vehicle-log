import Foundation
import SwiftData

/// The trips and totals that go into an exported report.
struct MileageReport {
    struct CategoryTotal: Identifiable {
        let category: TripCategory
        let tripCount: Int
        let miles: Double
        let deduction: Double
        var id: TripCategory { category }
    }

    let trips: [Trip]          // oldest first
    let startDate: Date
    let endDate: Date          // last day included
    let vehicleFilterName: String?
    let driverName: String

    var totalMiles: Double { trips.reduce(0) { $0 + $1.miles } }
    var totalDeduction: Double { trips.reduce(0) { $0 + $1.deduction } }
    var businessMiles: Double { trips.filter { $0.category == .business }.reduce(0) { $0 + $1.miles } }
    var businessUsePercent: Double { totalMiles > 0 ? businessMiles / totalMiles * 100 : 0 }

    var categoryTotals: [CategoryTotal] {
        TripCategory.allCases.compactMap { category in
            let matching = trips.filter { $0.category == category }
            guard !matching.isEmpty else { return nil }
            return CategoryTotal(category: category,
                                 tripCount: matching.count,
                                 miles: matching.reduce(0) { $0 + $1.miles },
                                 deduction: matching.reduce(0) { $0 + $1.deduction })
        }
    }

    /// Business trips with no business purpose written down.
    var missingPurposeCount: Int {
        trips.filter {
            $0.category == .business && $0.purpose.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }.count
    }

    /// Every vehicle that appears in the report.
    var vehicles: [Vehicle] {
        var seen = Set<PersistentIdentifier>()
        return trips.compactMap { $0.vehicle }.filter { seen.insert($0.persistentModelID).inserted }
    }

    var periodText: String {
        "\(startDate.formatted(date: .abbreviated, time: .omitted)) – \(endDate.formatted(date: .abbreviated, time: .omitted))"
    }

    var fileBaseName: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return "Mileage Log \(formatter.string(from: startDate)) to \(formatter.string(from: endDate))"
    }
}
