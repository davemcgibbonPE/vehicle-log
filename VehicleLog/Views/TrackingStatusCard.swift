import SwiftUI
import CoreLocation
import UIKit

/// The box at the top of the Trips screen showing whether tracking is on.
struct TrackingStatusCard: View {
    @EnvironmentObject private var tracker: TripTracker
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundStyle(color)
                    .frame(width: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline)
                    Text(subtitle).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
            }

            if let message = tracker.message {
                Text(message).font(.caption).foregroundStyle(.orange)
            }

            if tracker.isEnabled && tracker.authorization == .authorizedWhenInUse {
                Text("To log trips while the app is closed, set Location to “Always” in Settings.")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }

            HStack {
                if locationBlocked || (tracker.isEnabled && tracker.authorization == .authorizedWhenInUse) {
                    Button("Open Settings") { openAppSettings() }
                        .buttonStyle(.bordered)
                }
                if !tracker.isEnabled {
                    Button("Turn on auto-tracking") { tracker.setEnabled(true) }
                        .buttonStyle(.borderedProminent)
                } else if tracker.status == .driving {
                    Button("End trip now") { tracker.endTripManually() }
                        .buttonStyle(.bordered)
                } else if !locationBlocked {
                    Button("Start a trip now") { tracker.startTripManually() }
                        .buttonStyle(.bordered)
                }
            }
        }
        .padding(.vertical, 4)
    }

    private var locationBlocked: Bool {
        tracker.authorization == .denied || tracker.authorization == .restricted
    }

    private var icon: String {
        if locationBlocked { return "location.slash.fill" }
        switch tracker.status {
        case .off: return "pause.circle.fill"
        case .waiting: return "location.circle.fill"
        case .driving: return "car.circle.fill"
        }
    }

    private var color: Color {
        if locationBlocked { return .red }
        switch tracker.status {
        case .off: return .gray
        case .waiting: return .blue
        case .driving: return .green
        }
    }

    private var title: String {
        if locationBlocked { return "Location access is off" }
        switch tracker.status {
        case .off: return tracker.isEnabled ? "Waiting for permission" : "Auto-tracking is off"
        case .waiting: return "Watching for your next drive"
        case .driving: return "Trip in progress · \(tracker.currentTripMiles.milesText)"
        }
    }

    private var subtitle: String {
        if locationBlocked { return "Allow location in Settings so trips can be logged." }
        switch tracker.status {
        case .off:
            return "Turn it on and drives are logged automatically."
        case .waiting:
            return "Trips start on their own once you're driving faster than about 15 mph."
        case .driving:
            if let start = tracker.currentTripStart {
                return "Started \(start.formatted(date: .omitted, time: .shortened)). Ends after you've been stopped a few minutes."
            }
            return "Ends after you've been stopped a few minutes."
        }
    }

    private func openAppSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            openURL(url)
        }
    }
}
