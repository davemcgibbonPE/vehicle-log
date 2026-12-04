import Foundation
import CoreLocation
import SwiftData
import UserNotifications
import Combine

/// Watches your location in the background and records drives automatically.
///
/// How it works, in plain terms:
///  • While you're not driving it asks iOS for rough, low-power location updates, and also
///    sets an invisible fence (geofence) around where you parked.
///  • When you leave that fence or start moving faster than about 15 mph, it switches to
///    precise GPS and starts a trip.
///  • When you've been stopped for a few minutes (3 by default), it ends the trip, works out
///    the distance, picks the vehicle and category, and saves it.
///
/// The speed and time thresholds below are educated guesses. Tweak them after some real drives.
@MainActor
final class TripTracker: NSObject, ObservableObject {
    enum Status: Equatable {
        case off
        case waiting
        case driving
    }

    @Published private(set) var status: Status = .off
    @Published private(set) var isEnabled: Bool = AppSettings.trackingEnabled
    @Published private(set) var authorization: CLAuthorizationStatus = .notDetermined
    @Published private(set) var currentTripMiles: Double = 0
    @Published private(set) var currentTripStart: Date?
    @Published private(set) var lastLocation: CLLocation?
    @Published private(set) var message: String?

    // Tuning values (guesses)
    private let drivingSpeed: CLLocationSpeed = 6.7   // meters/second, about 15 mph
    private let movingSpeed: CLLocationSpeed = 2.2    // about 5 mph: slower than this counts as stopped
    private let parkedFenceRadius: CLLocationDistance = 150
    private let parkedFenceID = "parked-spot"

    private let manager = CLLocationManager()
    private let container: ModelContainer

    private var tripPoints: [CLLocation] = []
    private var tripStartDate: Date?
    private var lastMovingDate: Date?
    private var parkedLocation: CLLocation?
    private var previousLocation: CLLocation?
    private var fastFixCount = 0
    private var firstFastFix: CLLocation?
    private var confirmingSince: Date?
    private var manualStartPending = false
    private var connectedAudioName: String?
    private var checkTimer: Timer?

    init(container: ModelContainer) {
        self.container = container
        super.init()
        manager.delegate = self
        manager.activityType = .automotiveNavigation
        manager.pausesLocationUpdatesAutomatically = false
        authorization = manager.authorizationStatus
    }

    // MARK: - Things the screens can call

    func resumeIfEnabled() {
        if isEnabled { startTracking() }
    }

    func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
        AppSettings.trackingEnabled = enabled
        if enabled { startTracking() } else { stopTracking() }
    }

    /// Start a trip right now instead of waiting for the app to notice you're driving.
    func startTripManually() {
        if status == .off { setEnabled(true) }
        if let location = lastLocation ?? manager.location {
            beginTrip(at: location, startedManually: true)
        } else {
            manualStartPending = true
            message = "Getting your location…"
            switchToPreciseUpdates()
        }
    }

    func endTripManually() {
        finishTrip()
    }

    /// Ask for a single location fix (used by "Use my current location").
    func requestLocationOnce() {
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
        manager.requestLocation()
    }

    // MARK: - Starting and stopping

    private func startTracking() {
        switch manager.authorizationStatus {
        case .notDetermined:
            // iOS shows the permission pop-up. We carry on in locationManagerDidChangeAuthorization.
            manager.requestAlwaysAuthorization()
            return
        case .denied, .restricted:
            status = .off
            message = "Location access is turned off for Vehicle Log."
            return
        case .authorizedWhenInUse:
            // Ask iOS to upgrade to "Always" (it only shows this once).
            manager.requestAlwaysAuthorization()
        default:
            break
        }
        message = nil
        requestNotificationPermission()
        manager.allowsBackgroundLocationUpdates = true
        manager.showsBackgroundLocationIndicator = false
        manager.startMonitoringSignificantLocationChanges()
        if status != .driving { enterWaitingMode() }
        startTimer()
    }

    private func stopTracking() {
        if status == .driving { finishTrip() }
        manager.stopUpdatingLocation()
        manager.stopMonitoringSignificantLocationChanges()
        stopParkedFence()
        checkTimer?.invalidate()
        checkTimer = nil
        status = .off
    }

    /// Low-power mode while waiting for the next drive.
    private func enterWaitingMode() {
        status = .waiting
        fastFixCount = 0
        firstFastFix = nil
        confirmingSince = nil
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.distanceFilter = 100
        manager.startUpdatingLocation()
    }

    /// Precise GPS for a couple of minutes to check whether a drive has really started.
    private func switchToPreciseUpdates() {
        if confirmingSince == nil { confirmingSince = Date.now }
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = kCLDistanceFilterNone
        manager.startUpdatingLocation()
    }

    private func startTimer() {
        checkTimer?.invalidate()
        checkTimer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.timerTick()
            }
        }
    }

    private func timerTick() {
        let now = Date.now
        if status == .driving {
            checkForTripEnd(now: now)
        } else if status == .waiting, let since = confirmingSince, now.timeIntervalSince(since) > 120 {
            // We looked closely for 2 minutes and it wasn't a drive. Go back to low power.
            enterWaitingMode()
        }
    }

    // MARK: - Handling each new location

    private func process(_ location: CLLocation) {
        guard location.horizontalAccuracy >= 0, location.horizontalAccuracy <= 200 else { return }
        if let previous = previousLocation, location.timestamp <= previous.timestamp { return }

        let speed = effectiveSpeed(of: location)
        previousLocation = location
        lastLocation = location

        if manualStartPending {
            manualStartPending = false
            message = nil
            beginTrip(at: location, startedManually: true)
            return
        }

        switch status {
        case .off:
            break

        case .waiting:
            if speed >= drivingSpeed {
                if firstFastFix == nil { firstFastFix = location }
                fastFixCount += 1
                if fastFixCount >= 2 {
                    beginTrip(at: location, startedManually: false)
                } else {
                    switchToPreciseUpdates()
                }
            } else {
                fastFixCount = 0
                firstFastFix = nil
                if speed < movingSpeed && location.horizontalAccuracy <= 100 {
                    parkedLocation = location
                }
            }

        case .driving:
            addTripPoint(location)
            if speed >= movingSpeed { lastMovingDate = location.timestamp }
            checkForTripEnd(now: location.timestamp)
        }
    }

    /// GPS speed if iOS gives one, otherwise distance ÷ time since the last fix.
    private func effectiveSpeed(of location: CLLocation) -> CLLocationSpeed {
        if location.speed >= 0 { return location.speed }
        guard let previous = previousLocation else { return 0 }
        let seconds = location.timestamp.timeIntervalSince(previous.timestamp)
        guard seconds > 0 else { return 0 }
        return location.distance(from: previous) / seconds
    }

    // MARK: - Trips

    private func beginTrip(at location: CLLocation, startedManually: Bool) {
        guard status != .driving else { return }
        let firstMoving = firstFastFix ?? location
        var points: [CLLocation] = []
        var startDate = firstMoving.timestamp

        // By the time we notice you're driving you've already gone a little way,
        // so start the trip from where you were parked.
        if !startedManually, let parked = parkedLocation, parked.distance(from: firstMoving) < 3000 {
            points.append(parked)
            let gap = parked.distance(from: firstMoving) / max(firstMoving.speed, 5)
            startDate = firstMoving.timestamp.addingTimeInterval(-min(gap, 600))
        }
        points.append(firstMoving)
        if location !== firstMoving { points.append(location) }

        tripPoints = points
        tripStartDate = startDate
        lastMovingDate = startedManually ? Date.now : location.timestamp
        currentTripStart = startDate
        currentTripMiles = Self.distance(of: points) / Units.metersPerMile
        connectedAudioName = VehicleDetector.connectedCarAudioName()
        fastFixCount = 0
        firstFastFix = nil
        confirmingSince = nil
        status = .driving

        stopParkedFence()
        manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        manager.distanceFilter = kCLDistanceFilterNone
        manager.startUpdatingLocation()
    }

    private func addTripPoint(_ location: CLLocation) {
        guard location.horizontalAccuracy <= 65 else { return }
        if let last = tripPoints.last {
            let step = location.distance(from: last)
            if step < 15 { return }  // ignore GPS jitter
            currentTripMiles += step / Units.metersPerMile
        }
        tripPoints.append(location)
        if connectedAudioName == nil {
            connectedAudioName = VehicleDetector.connectedCarAudioName()
        }
    }

    private func checkForTripEnd(now: Date) {
        guard status == .driving, let lastMoving = lastMovingDate else { return }
        if now.timeIntervalSince(lastMoving) >= Double(AppSettings.stopMinutes) * 60 {
            finishTrip()
        }
    }

    private func finishTrip() {
        guard status == .driving else { return }
        let points = tripPoints
        let startDate = tripStartDate ?? points.first?.timestamp ?? Date.now
        let endDate = max(lastMovingDate ?? Date.now, startDate)
        let audioName = connectedAudioName

        tripPoints = []
        tripStartDate = nil
        lastMovingDate = nil
        currentTripStart = nil
        currentTripMiles = 0
        connectedAudioName = nil
        enterWaitingMode()

        guard let first = points.first, let last = points.last else { return }
        parkedLocation = last
        startParkedFence(at: last)

        let meters = Self.distance(of: points)
        guard meters / Units.metersPerMile >= AppSettings.minimumTripMiles else { return }

        saveTrip(points: points, startDate: startDate, endDate: endDate,
                 start: first.coordinate, end: last.coordinate, meters: meters, audioName: audioName)
    }

    private func saveTrip(points: [CLLocation], startDate: Date, endDate: Date,
                          start: CLLocationCoordinate2D, end: CLLocationCoordinate2D,
                          meters: CLLocationDistance, audioName: String?) {
        let context = container.mainContext
        let vehicles = (try? context.fetch(FetchDescriptor<Vehicle>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
        let places = (try? context.fetch(FetchDescriptor<SavedPlace>())) ?? []
        let pick = VehicleDetector.pickVehicle(from: vehicles, connectedName: audioName)

        let trip = Trip(startDate: startDate, endDate: endDate, start: start, end: end, distanceMeters: meters)
        trip.vehicle = pick.vehicle
        trip.routeCoordinates = Self.thinOut(points.map { $0.coordinate }, maxPoints: 400)

        let decision = CategoryEngine.decide(startDate: startDate, start: start, end: end,
                                             vehicle: pick.vehicle, places: places)
        trip.category = decision.category
        trip.purpose = decision.purpose
        trip.categoryReason = [decision.reason, pick.reason].filter { !$0.isEmpty }.joined(separator: " ")
        trip.startAddress = CategoryEngine.nearestPlace(containing: start, in: places)?.name ?? ""
        trip.endAddress = CategoryEngine.nearestPlace(containing: end, in: places)?.name ?? ""

        context.insert(trip)
        try? context.save()

        Task {
            await self.fillInAddresses(for: trip)
            self.sendTripNotification(for: trip)
        }
    }

    private func fillInAddresses(for trip: Trip) async {
        if trip.startAddress.isEmpty {
            trip.startAddress = await AddressFormatter.lookUp(trip.startCoordinate)
                ?? AddressFormatter.coordinateText(trip.startCoordinate)
        }
        if trip.endAddress.isEmpty {
            trip.endAddress = await AddressFormatter.lookUp(trip.endCoordinate)
                ?? AddressFormatter.coordinateText(trip.endCoordinate)
        }
        try? container.mainContext.save()
    }

    // MARK: - Geofence around where you parked

    private func startParkedFence(at location: CLLocation) {
        guard manager.authorizationStatus == .authorizedAlways,
              CLLocationManager.isMonitoringAvailable(for: CLCircularRegion.self) else { return }
        stopParkedFence()
        let region = CLCircularRegion(center: location.coordinate, radius: parkedFenceRadius, identifier: parkedFenceID)
        region.notifyOnEntry = false
        region.notifyOnExit = true
        manager.startMonitoring(for: region)
    }

    private func stopParkedFence() {
        for region in manager.monitoredRegions where region.identifier == parkedFenceID {
            manager.stopMonitoring(for: region)
        }
    }

    // MARK: - Notifications

    private func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    private func sendTripNotification(for trip: Trip) {
        guard AppSettings.notifyAfterTrip else { return }
        let content = UNMutableNotificationContent()
        content.title = "Trip logged: \(trip.miles.milesText)"
        content.body = "\(trip.category.displayName) trip to \(trip.toText). Open Vehicle Log to change it."
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
    }

    // MARK: - Helpers

    nonisolated static func distance(of points: [CLLocation]) -> CLLocationDistance {
        guard points.count > 1 else { return 0 }
        var total: CLLocationDistance = 0
        for index in 1..<points.count {
            total += points[index].distance(from: points[index - 1])
        }
        return total
    }

    /// Keep at most `maxPoints` points so the saved route stays small.
    nonisolated static func thinOut(_ coordinates: [CLLocationCoordinate2D], maxPoints: Int) -> [CLLocationCoordinate2D] {
        guard coordinates.count > maxPoints, maxPoints > 1 else { return coordinates }
        let step = Double(coordinates.count - 1) / Double(maxPoints - 1)
        return (0..<maxPoints).map { coordinates[Int((Double($0) * step).rounded())] }
    }
}

// MARK: - Messages from iOS's location service

extension TripTracker: CLLocationManagerDelegate {
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        MainActor.assumeIsolated {
            for location in locations {
                self.process(location)
            }
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let newStatus = manager.authorizationStatus
        MainActor.assumeIsolated {
            self.authorization = newStatus
            switch newStatus {
            case .authorizedAlways, .authorizedWhenInUse:
                if self.isEnabled && self.status == .off { self.startTracking() }
            case .denied, .restricted:
                if self.isEnabled { self.stopTracking() }
            default:
                break
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didExitRegion region: CLRegion) {
        MainActor.assumeIsolated {
            if self.status == .waiting { self.switchToPreciseUpdates() }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Usually temporary (for example no GPS signal in a garage). Nothing to do.
    }
}
