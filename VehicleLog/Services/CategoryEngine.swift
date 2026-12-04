import Foundation
import CoreLocation

/// What the app decided about a trip, and why.
struct CategoryDecision {
    var category: TripCategory
    var purpose: String
    var reason: String
}

/// Picks a category for each trip automatically, so you rarely have to.
///
/// Rules, checked in this order (the first one that applies wins):
///  1. The vehicle is set to "always log as" a category (e.g. a work truck → Business).
///  2. Home → Work or Work → Home → Commute.
///  3. The trip ends at a saved place that has a category (client → Business, doctor → Medical...).
///  4. The trip starts at such a place and doesn't end at Home (e.g. client → next client).
///  5. The trip starts during your work hours on a work day → your work-hours category (Business by default).
///  6. Otherwise → your "other times" category (Personal by default).
enum CategoryEngine {
    static func decide(startDate: Date,
                       start: CLLocationCoordinate2D,
                       end: CLLocationCoordinate2D,
                       vehicle: Vehicle?,
                       places: [SavedPlace]) -> CategoryDecision {
        let startPlace = nearestPlace(containing: start, in: places)
        let endPlace = nearestPlace(containing: end, in: places)

        // 1. Vehicle rule
        if let vehicle, let category = vehicle.defaultCategory {
            return CategoryDecision(
                category: category,
                purpose: purpose(for: category, place: endPlace),
                reason: "\(vehicle.displayName) is set to always log \(category.displayName) trips."
            )
        }

        // 2. Commute between Home and Work
        if let from = startPlace, let to = endPlace {
            if from.kind == .home && to.kind == .work && to.category == nil {
                return CategoryDecision(category: .commute, purpose: "Commute to \(to.name)",
                                        reason: "Home to work counts as commuting.")
            }
            if from.kind == .work && to.kind == .home && from.category == nil {
                return CategoryDecision(category: .commute, purpose: "Commute home",
                                        reason: "Work to home counts as commuting.")
            }
        }

        // 3. Destination is a saved place with a category
        if let to = endPlace, let category = to.category {
            return CategoryDecision(category: category, purpose: purpose(for: category, place: to),
                                    reason: "Trip ended at \(to.name), which is set to \(category.displayName).")
        }

        // 4. Leaving a saved place with a category (not heading home)
        if let from = startPlace, let category = from.category, endPlace?.kind != .home {
            return CategoryDecision(category: category, purpose: "Travel from \(from.name)",
                                    reason: "Trip started at \(from.name), which is set to \(category.displayName).")
        }

        // 5. Work hours
        if AppSettings.useWorkHoursRule && isDuringWorkHours(startDate) {
            let category = AppSettings.workHoursCategory
            return CategoryDecision(category: category, purpose: purpose(for: category, place: endPlace),
                                    reason: "Started during your work hours.")
        }

        // 6. Everything else
        let category = AppSettings.otherHoursCategory
        return CategoryDecision(category: category, purpose: purpose(for: category, place: endPlace),
                                reason: AppSettings.useWorkHoursRule ? "Started outside your work hours." : "Your default category.")
    }

    static func isDuringWorkHours(_ date: Date) -> Bool {
        let calendar = Calendar.current
        let weekday = calendar.component(.weekday, from: date)
        let hour = calendar.component(.hour, from: date)
        let startHour = AppSettings.workStartHour
        let endHour = AppSettings.workEndHour
        guard endHour > startHour else { return false }
        return AppSettings.workdays.contains(weekday) && hour >= startHour && hour < endHour
    }

    /// The closest saved place whose circle contains the point.
    static func nearestPlace(containing point: CLLocationCoordinate2D, in places: [SavedPlace]) -> SavedPlace? {
        places
            .filter { $0.contains(point) }
            .min { $0.distance(to: point) < $1.distance(to: point) }
    }

    /// A starting purpose. Business trips to an unknown place are left blank on purpose,
    /// so the Reports screen can remind you to add a real one.
    private static func purpose(for category: TripCategory, place: SavedPlace?) -> String {
        switch category {
        case .business:
            if let place { return "Visit \(place.name)" }
            return ""
        case .medical:
            return place.map { "Medical appointment at \($0.name)" } ?? "Medical appointment"
        case .charity:
            return place.map { "Volunteering at \($0.name)" } ?? "Charitable volunteer work"
        case .commute, .personal:
            return ""
        }
    }
}
