import Foundation
import AVFoundation

/// Works out which vehicle you're driving.
enum VehicleDetector {
    /// The name of the car audio system the iPhone is playing through (Bluetooth or CarPlay), if any.
    ///
    /// GUESS: this reads the current audio route. It works well when your phone is connected
    /// to the car's Bluetooth or CarPlay, but iOS doesn't always report it while the app is
    /// in the background. When it can't tell, the app falls back to your default vehicle.
    static func connectedCarAudioName() -> String? {
        let carPorts: [AVAudioSession.Port] = [.carAudio, .bluetoothA2DP, .bluetoothHFP, .bluetoothLE]
        let outputs = AVAudioSession.sharedInstance().currentRoute.outputs
        return outputs.first { carPorts.contains($0.portType) }?.portName
    }

    /// Choose a vehicle for a trip, with a short explanation.
    static func pickVehicle(from vehicles: [Vehicle], connectedName: String?) -> (vehicle: Vehicle?, reason: String) {
        if let connected = connectedName?.lowercased(), !connected.isEmpty {
            let match = vehicles.first { vehicle in
                let name = vehicle.bluetoothName.lowercased().trimmingCharacters(in: .whitespaces)
                return !name.isEmpty && (connected.contains(name) || name.contains(connected))
            }
            if let match {
                return (match, "Vehicle matched by its Bluetooth connection.")
            }
        }
        if let preferred = vehicles.first(where: { $0.isDefault }) {
            return (preferred, "Used your default vehicle.")
        }
        if vehicles.count == 1 {
            return (vehicles[0], "Used your only vehicle.")
        }
        return (nil, vehicles.isEmpty ? "" : "Couldn't tell which vehicle. Please pick one.")
    }
}
