import SwiftUI

/// The five default trip categories.
/// The raw values ("business", "personal", ...) are saved in the database, so don't rename them.
enum TripCategory: String, Codable, CaseIterable, Identifiable {
    case business
    case personal
    case commute
    case medical
    case charity

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .business: return "Business"
        case .personal: return "Personal"
        case .commute: return "Commute"
        case .medical: return "Medical"
        case .charity: return "Charity"
        }
    }

    /// SF Symbols icon name.
    var symbol: String {
        switch self {
        case .business: return "briefcase.fill"
        case .personal: return "house.fill"
        case .commute: return "building.2.fill"
        case .medical: return "cross.case.fill"
        case .charity: return "heart.fill"
        }
    }

    var color: Color {
        switch self {
        case .business: return .blue
        case .personal: return .gray
        case .commute: return .orange
        case .medical: return .red
        case .charity: return .pink
        }
    }

    /// Whether the IRS standard mileage rate gives a deduction for this kind of trip.
    /// Commuting and personal driving are never deductible.
    var isDeductible: Bool {
        switch self {
        case .business, .medical, .charity: return true
        case .personal, .commute: return false
        }
    }
}

enum Units {
    static let metersPerMile = 1609.344
}

extension Double {
    /// "12.3 mi"
    var milesText: String { String(format: "%.1f mi", self) }
    /// "$1,234.56"
    var dollarsText: String { formatted(.currency(code: "USD")) }
}
