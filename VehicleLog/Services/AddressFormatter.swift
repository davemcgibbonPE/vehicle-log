import Foundation
import CoreLocation

enum AddressFormatter {
    /// A short, readable address such as "1600 Main St, Austin, TX".
    static func short(_ placemark: CLPlacemark) -> String {
        var parts: [String] = []
        if let name = placemark.name { parts.append(name) }
        if let city = placemark.locality, city != placemark.name { parts.append(city) }
        if let state = placemark.administrativeArea { parts.append(state) }
        return parts.joined(separator: ", ")
    }

    static func coordinateText(_ coordinate: CLLocationCoordinate2D) -> String {
        String(format: "%.4f, %.4f", coordinate.latitude, coordinate.longitude)
    }

    /// Looks up the street address for a point. Needs an internet connection.
    static func lookUp(_ coordinate: CLLocationCoordinate2D) async -> String? {
        let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        guard let placemarks = try? await CLGeocoder().reverseGeocodeLocation(location),
              let placemark = placemarks.first else { return nil }
        let text = short(placemark)
        return text.isEmpty ? nil : text
    }
}
