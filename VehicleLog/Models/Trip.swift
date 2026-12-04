import Foundation
import SwiftData
import CoreLocation

/// One drive from A to B.
@Model
final class Trip {
    var startDate: Date = Date.now
    var endDate: Date = Date.now
    var startLatitude: Double = 0
    var startLongitude: Double = 0
    var endLatitude: Double = 0
    var endLongitude: Double = 0
    var startAddress: String = ""
    var endAddress: String = ""
    var distanceMeters: Double = 0
    var categoryRaw: String = "personal"
    /// The IRS requires a business purpose for each business trip (e.g. "Meeting with Acme Corp").
    var purpose: String = ""
    var notes: String = ""
    /// A plain-English explanation of why the app picked the category.
    var categoryReason: String = ""
    /// Set once you've looked at (or changed) the trip.
    var isReviewed: Bool = false
    var isManualEntry: Bool = false
    var vehicle: Vehicle?
    /// The route as a list of [latitude, longitude] pairs, used to draw the map.
    @Attribute(.externalStorage) var routeData: Data? = nil

    init(startDate: Date, endDate: Date,
         start: CLLocationCoordinate2D, end: CLLocationCoordinate2D,
         distanceMeters: Double) {
        self.startDate = startDate
        self.endDate = endDate
        self.startLatitude = start.latitude
        self.startLongitude = start.longitude
        self.endLatitude = end.latitude
        self.endLongitude = end.longitude
        self.distanceMeters = distanceMeters
    }

    var category: TripCategory {
        get { TripCategory(rawValue: categoryRaw) ?? .personal }
        set { categoryRaw = newValue.rawValue }
    }

    var miles: Double {
        get { distanceMeters / Units.metersPerMile }
        set { distanceMeters = newValue * Units.metersPerMile }
    }

    var startCoordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: startLatitude, longitude: startLongitude)
    }

    var endCoordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: endLatitude, longitude: endLongitude)
    }

    /// Hand-entered trips have no GPS position.
    var hasLocation: Bool {
        !(startLatitude == 0 && startLongitude == 0) && !(endLatitude == 0 && endLongitude == 0)
    }

    var routeCoordinates: [CLLocationCoordinate2D] {
        get {
            guard let data = routeData,
                  let pairs = try? JSONDecoder().decode([[Double]].self, from: data) else { return [] }
            return pairs.compactMap { pair in
                pair.count == 2 ? CLLocationCoordinate2D(latitude: pair[0], longitude: pair[1]) : nil
            }
        }
        set {
            routeData = try? JSONEncoder().encode(newValue.map { [$0.latitude, $0.longitude] })
        }
    }

    /// IRS rate for this trip's category and year, in dollars per mile.
    var rate: Double { MileageRates.rate(for: category, on: startDate) }

    /// Estimated deduction in dollars.
    var deduction: Double { miles * rate }

    var fromText: String { startAddress.isEmpty ? "Unknown start" : startAddress }
    var toText: String { endAddress.isEmpty ? "Unknown destination" : endAddress }
}
