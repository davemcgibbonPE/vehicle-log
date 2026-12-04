import Foundation
import SwiftData
import CoreLocation

/// Fills the app with pretend trips so you can see how it works (handy in the Simulator).
/// The sample places are in Austin, Texas.
enum SampleData {
    @MainActor
    static func addSampleTrips(to context: ModelContext) {
        var vehicles = (try? context.fetch(FetchDescriptor<Vehicle>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
        if vehicles.isEmpty {
            let car = Vehicle(name: "Family car", make: "Toyota", modelName: "Camry", year: 2021, licensePlate: "ABC-1234")
            car.isDefault = true
            car.bluetoothName = "Camry"
            car.odometerAtYearStart = 41_250
            let truck = Vehicle(name: "Work truck", make: "Ford", modelName: "F-150", year: 2023, licensePlate: "WRK-5678")
            truck.defaultCategory = .business
            truck.createdAt = Date.now.addingTimeInterval(1)
            context.insert(car)
            context.insert(truck)
            vehicles = [car, truck]
        }

        var places = (try? context.fetch(FetchDescriptor<SavedPlace>())) ?? []
        if places.isEmpty {
            places = [
                SavedPlace(name: "Home", kind: .home, coordinate: .init(latitude: 30.2849, longitude: -97.7341)),
                SavedPlace(name: "Office", kind: .work, coordinate: .init(latitude: 30.2672, longitude: -97.7431)),
                SavedPlace(name: "Acme Corp (client)", kind: .client, coordinate: .init(latitude: 30.4021, longitude: -97.7253)),
                SavedPlace(name: "Dr. Lee's office", kind: .medical, coordinate: .init(latitude: 30.3072, longitude: -97.7560)),
                SavedPlace(name: "Community food bank", kind: .charity, coordinate: .init(latitude: 30.2200, longitude: -97.7000)),
            ]
            places.forEach { context.insert($0) }
        }

        func place(_ kind: PlaceKind) -> (String, CLLocationCoordinate2D) {
            let found = places.first { $0.kind == kind } ?? places[0]
            return (found.name, found.coordinate)
        }
        let grocery = ("H-E-B grocery", CLLocationCoordinate2D(latitude: 30.2500, longitude: -97.7700))
        let hardware = ("Hardware store", CLLocationCoordinate2D(latitude: 30.3300, longitude: -97.7100))

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date.now)
        let defaultCar = vehicles.first { $0.isDefault } ?? vehicles.first
        let truck = vehicles.first { $0.defaultCategory == .business }

        for daysAgo in 1...14 {
            guard let day = calendar.date(byAdding: .day, value: -daysAgo, to: today) else { continue }
            let weekday = calendar.component(.weekday, from: day)
            let isWeekend = weekday == 1 || weekday == 7
            var legs: [(from: (String, CLLocationCoordinate2D), to: (String, CLLocationCoordinate2D), hour: Double, vehicle: Vehicle?)] = []
            if isWeekend {
                legs = [(place(.home), grocery, 10, defaultCar), (grocery, place(.home), 11, defaultCar)]
                if weekday == 7 { legs.append((place(.home), place(.charity), 13, defaultCar)) }
            } else {
                legs = [
                    (place(.home), place(.work), 7.75, defaultCar),
                    (place(.work), place(.client), 10.5, daysAgo % 3 == 0 ? truck ?? defaultCar : defaultCar),
                    (place(.client), place(.work), 13, defaultCar),
                    (place(.work), place(.home), 17.5, defaultCar),
                ]
                if daysAgo == 4 { legs.append((place(.home), place(.medical), 18.5, defaultCar)) }
                if daysAgo == 2 { legs.append((place(.work), hardware, 12, defaultCar)) }
            }

            for leg in legs {
                let start = day.addingTimeInterval(leg.hour * 3600)
                let straight = CLLocation(latitude: leg.from.1.latitude, longitude: leg.from.1.longitude)
                    .distance(from: CLLocation(latitude: leg.to.1.latitude, longitude: leg.to.1.longitude))
                let meters = straight * 1.3  // roads aren't straight lines
                let minutes = max(6, meters / Units.metersPerMile / 28 * 60)
                let trip = Trip(startDate: start, endDate: start.addingTimeInterval(minutes * 60),
                                start: leg.from.1, end: leg.to.1, distanceMeters: meters)
                trip.startAddress = leg.from.0
                trip.endAddress = leg.to.0
                trip.vehicle = leg.vehicle
                let middle = CLLocationCoordinate2D(latitude: (leg.from.1.latitude + leg.to.1.latitude) / 2 + 0.004,
                                                    longitude: (leg.from.1.longitude + leg.to.1.longitude) / 2 - 0.004)
                trip.routeCoordinates = [leg.from.1, middle, leg.to.1]
                let decision = CategoryEngine.decide(startDate: start, start: leg.from.1, end: leg.to.1,
                                                     vehicle: leg.vehicle, places: places)
                trip.category = decision.category
                trip.purpose = decision.purpose
                trip.categoryReason = decision.reason + " (Sample trip.)"
                trip.isReviewed = daysAgo > 3
                context.insert(trip)
            }
        }
        try? context.save()
    }

    @MainActor
    static func deleteAllTrips(in context: ModelContext) {
        let trips = (try? context.fetch(FetchDescriptor<Trip>())) ?? []
        for trip in trips { context.delete(trip) }
        try? context.save()
    }
}
