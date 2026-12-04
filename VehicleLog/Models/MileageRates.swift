import Foundation

/// IRS standard mileage rates, in dollars per mile.
struct MileageRates: Equatable {
    var business: Double
    var medical: Double
    var charity: Double

    func rate(for category: TripCategory) -> Double {
        switch category {
        case .business: return business
        case .medical: return medical
        case .charity: return charity
        case .personal, .commute: return 0
        }
    }

    /// Rates published by the IRS each year.
    /// Source: https://www.irs.gov/tax-professionals/standard-mileage-rates
    /// 2026 = 72.5¢ business, 20.5¢ medical, 14¢ charity (IRS news release IR-2025-128).
    /// The IRS usually announces next year's rates in mid-December: add a new line here when it does.
    static let published: [Int: MileageRates] = [
        2024: MileageRates(business: 0.67, medical: 0.21, charity: 0.14),
        2025: MileageRates(business: 0.70, medical: 0.21, charity: 0.14),
        2026: MileageRates(business: 0.725, medical: 0.205, charity: 0.14),
    ]

    static var latestPublishedYear: Int { published.keys.max() ?? 2026 }

    /// The rates to use for a given tax year.
    /// If you switched on custom rates in Settings, those win.
    /// For a year the app doesn't know yet, it uses the closest year it does know.
    static func forYear(_ year: Int) -> MileageRates {
        if AppSettings.useCustomRates { return AppSettings.customRates }
        return forYearIgnoringCustom(year)
    }

    /// The published IRS rates for a year, ignoring any custom rates.
    static func forYearIgnoringCustom(_ year: Int) -> MileageRates {
        if let rates = published[year] { return rates }
        let earliest = published.keys.min() ?? latestPublishedYear
        let nearest = year > latestPublishedYear ? latestPublishedYear : earliest
        return published[nearest] ?? MileageRates(business: 0.725, medical: 0.205, charity: 0.14)
    }

    static func rate(for category: TripCategory, on date: Date) -> Double {
        forYear(Calendar.current.component(.year, from: date)).rate(for: category)
    }
}
