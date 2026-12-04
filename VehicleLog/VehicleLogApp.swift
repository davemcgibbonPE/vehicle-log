import SwiftUI
import SwiftData

/// The starting point of the app. iOS runs this first.
@main
struct VehicleLogApp: App {
    /// The on-device database that stores trips, vehicles and saved places.
    private let container: ModelContainer
    /// Watches your location and records drives.
    private let tracker: TripTracker

    init() {
        AppSettings.registerDefaults()
        do {
            container = try ModelContainer(for: Trip.self, Vehicle.self, SavedPlace.self)
        } catch {
            fatalError("Could not open the trip database: \(error)")
        }
        tracker = TripTracker(container: container)
        // If auto-tracking was on last time, switch it back on. This also runs when
        // iOS relaunches the app in the background because you started moving.
        tracker.resumeIfEnabled()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(tracker)
        }
        .modelContainer(container)
    }
}
