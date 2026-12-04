import SwiftUI
import SwiftData
import MapKit
import CoreLocation

/// Home, Work and places you visit often. Trips to these places get categorized automatically.
struct PlacesView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \SavedPlace.name) private var places: [SavedPlace]
    @State private var editing: SavedPlace?
    @State private var adding = false

    var body: some View {
        List {
            Section {
                ForEach(places) { place in
                    Button {
                        editing = place
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: place.kind.symbol)
                                .foregroundStyle(Color.accentColor)
                                .frame(width: 28)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(place.name).font(.headline)
                                Text(place.category.map { "Trips here: \($0.displayName)" } ?? place.kind.displayName)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .foregroundStyle(.primary)
                }
                .onDelete { offsets in
                    for index in offsets { context.delete(places[index]) }
                }
            } footer: {
                Text("Add Home and Work first, so drives between them are logged as Commute. Then add places like clients, job sites, your doctor or a charity you volunteer for.")
            }
        }
        .overlay {
            if places.isEmpty {
                ContentUnavailableView("No saved places", systemImage: "mappin.and.ellipse",
                                       description: Text("Tap + to add Home, Work, and places you visit often."))
            }
        }
        .navigationTitle("Saved places")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    adding = true
                } label: {
                    Label("Add place", systemImage: "plus")
                }
            }
        }
        .sheet(item: $editing) { place in
            PlaceEditView(place: place)
        }
        .sheet(isPresented: $adding) {
            PlaceEditView(place: nil)
        }
    }
}

/// Add or edit a saved place.
struct PlaceEditView: View {
    let place: SavedPlace?

    @EnvironmentObject private var tracker: TripTracker
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var kind: PlaceKind = .home
    @State private var category: TripCategory?
    @State private var radius: Double = 150
    @State private var coordinate: CLLocationCoordinate2D?
    @State private var address = ""
    @State private var searchText = ""
    @State private var message: String?
    @State private var waitingForLocation = false
    @State private var position: MapCameraPosition = .automatic
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Place") {
                    TextField("Name (e.g. Home, Office, Acme Corp)", text: $name)
                    Picker("Type", selection: kindBinding) {
                        ForEach(PlaceKind.allCases) { option in
                            Label(option.displayName, systemImage: option.symbol).tag(option)
                        }
                    }
                    Picker("Trips here are", selection: $category) {
                        Text("No set category").tag(TripCategory?.none)
                        ForEach(TripCategory.allCases) { option in
                            Text(option.displayName).tag(TripCategory?.some(option))
                        }
                    }
                }

                Section {
                    HStack {
                        TextField("Search for an address", text: $searchText)
                            .onSubmit(search)
                        Button("Find", action: search)
                            .disabled(searchText.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                    Button {
                        useCurrentLocation()
                    } label: {
                        Label("Use my current location", systemImage: "location.fill")
                    }
                    if let message {
                        Text(message).font(.caption).foregroundStyle(.secondary)
                    }
                    if let coordinate {
                        Map(position: $position) {
                            Marker(name.isEmpty ? "Place" : name, coordinate: coordinate)
                            MapCircle(center: coordinate, radius: radius)
                                .foregroundStyle(.blue.opacity(0.2))
                                .stroke(.blue, lineWidth: 1)
                        }
                        .frame(height: 200)
                        .listRowInsets(EdgeInsets())
                        Stepper(value: $radius, in: 50...1000, step: 50) {
                            Text("Radius: \(Int(radius)) m")
                        }
                    }
                } header: {
                    Text("Location")
                } footer: {
                    Text("A trip counts as going to this place if it ends inside the circle.")
                }
            }
            .navigationTitle(place == nil ? "Add place" : "Edit place")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || coordinate == nil)
                }
            }
            .onAppear(perform: load)
            .onChange(of: tracker.lastLocation) { _, newLocation in
                guard waitingForLocation, let newLocation else { return }
                waitingForLocation = false
                setCoordinate(newLocation.coordinate)
                lookUpAddress(for: newLocation.coordinate)
            }
        }
    }

    /// Changing the type also suggests a matching category.
    private var kindBinding: Binding<PlaceKind> {
        Binding(get: { kind }, set: { newKind in
            kind = newKind
            category = newKind.suggestedCategory
            if name.isEmpty && (newKind == .home || newKind == .work) {
                name = newKind == .home ? "Home" : "Work"
            }
        })
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        guard let place else { return }
        name = place.name
        kind = place.kind
        category = place.category
        radius = place.radiusMeters
        address = place.address
        setCoordinate(place.coordinate)
        if !address.isEmpty { message = address }
    }

    private func setCoordinate(_ newCoordinate: CLLocationCoordinate2D) {
        coordinate = newCoordinate
        position = .region(MKCoordinateRegion(center: newCoordinate, latitudinalMeters: 800, longitudinalMeters: 800))
    }

    private func useCurrentLocation() {
        if let recent = tracker.lastLocation, Date.now.timeIntervalSince(recent.timestamp) < 120 {
            setCoordinate(recent.coordinate)
            lookUpAddress(for: recent.coordinate)
        } else {
            waitingForLocation = true
            message = "Finding your location…"
            tracker.requestLocationOnce()
        }
    }

    private func lookUpAddress(for point: CLLocationCoordinate2D) {
        Task {
            if let found = await AddressFormatter.lookUp(point) {
                address = found
                message = found
            } else {
                message = "Location set."
            }
        }
    }

    private func search() {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return }
        message = "Searching…"
        Task {
            do {
                let placemarks = try await CLGeocoder().geocodeAddressString(query)
                if let placemark = placemarks.first, let location = placemark.location {
                    setCoordinate(location.coordinate)
                    address = AddressFormatter.short(placemark)
                    message = address
                } else {
                    message = "No match found. Try adding the city."
                }
            } catch {
                message = "Couldn't find that address. Try adding the city and state."
            }
        }
    }

    private func save() {
        guard let coordinate else { return }
        let target = place ?? SavedPlace(name: name, kind: kind, coordinate: coordinate)
        target.name = name.trimmingCharacters(in: .whitespaces)
        target.kind = kind
        target.category = category
        target.latitude = coordinate.latitude
        target.longitude = coordinate.longitude
        target.radiusMeters = radius
        target.address = address
        if place == nil {
            context.insert(target)
        }
        dismiss()
    }
}
