import Foundation
import SwiftData
import CoreLocation

enum PlaceKind: String, Codable, CaseIterable, Identifiable {
    case home, work, client, medical, charity, other

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .home: return "Home"
        case .work: return "Work / office"
        case .client: return "Client or job site"
        case .medical: return "Doctor / medical"
        case .charity: return "Charity / volunteering"
        case .other: return "Other"
        }
    }

    var symbol: String {
        switch self {
        case .home: return "house.fill"
        case .work: return "building.2.fill"
        case .client: return "briefcase.fill"
        case .medical: return "cross.case.fill"
        case .charity: return "heart.fill"
        case .other: return "mappin"
        }
    }

    /// The category suggested when you pick this kind of place.
    /// Home and Work have none on purpose: Home → Work trips are logged as Commute.
    var suggestedCategory: TripCategory? {
        switch self {
        case .home, .work, .other: return nil
        case .client: return .business
        case .medical: return .medical
        case .charity: return .charity
        }
    }
}

/// A place you visit often (Home, Office, a client, your doctor).
/// Trips ending here get categorized automatically.
@Model
final class SavedPlace {
    var name: String = ""
    var latitude: Double = 0
    var longitude: Double = 0
    var radiusMeters: Double = 150
    var kindRaw: String = "other"
    var categoryRaw: String? = nil
    var address: String = ""

    init(name: String, kind: PlaceKind, coordinate: CLLocationCoordinate2D) {
        self.name = name
        self.kindRaw = kind.rawValue
        self.latitude = coordinate.latitude
        self.longitude = coordinate.longitude
        self.categoryRaw = kind.suggestedCategory?.rawValue
    }

    var kind: PlaceKind {
        get { PlaceKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }

    var category: TripCategory? {
        get { categoryRaw.flatMap { TripCategory(rawValue: $0) } }
        set { categoryRaw = newValue?.rawValue }
    }

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    /// Distance in meters from this place to a point.
    func distance(to point: CLLocationCoordinate2D) -> CLLocationDistance {
        CLLocation(latitude: latitude, longitude: longitude)
            .distance(from: CLLocation(latitude: point.latitude, longitude: point.longitude))
    }

    func contains(_ point: CLLocationCoordinate2D) -> Bool {
        distance(to: point) <= radiusMeters
    }
}
