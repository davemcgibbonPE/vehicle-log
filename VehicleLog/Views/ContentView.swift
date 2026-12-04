import SwiftUI

/// The four tabs along the bottom of the screen.
struct ContentView: View {
    var body: some View {
        TabView {
            TripsView()
                .tabItem { Label("Trips", systemImage: "car.fill") }
            VehiclesView()
                .tabItem { Label("Vehicles", systemImage: "car.2.fill") }
            ReportsView()
                .tabItem { Label("Reports", systemImage: "doc.text.fill") }
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape.fill") }
        }
    }
}
