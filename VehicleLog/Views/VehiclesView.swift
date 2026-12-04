import SwiftUI
import SwiftData

/// Your list of vehicles.
struct VehiclesView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @State private var editing: Vehicle?
    @State private var adding = false

    var body: some View {
        NavigationStack {
            List {
                if vehicles.isEmpty {
                    ContentUnavailableView(
                        "No vehicles yet",
                        systemImage: "car.2",
                        description: Text("Add each car you drive. Trips are matched to a vehicle by its Bluetooth or CarPlay connection, or to your default vehicle.")
                    )
                }
                ForEach(vehicles) { vehicle in
                    Button {
                        editing = vehicle
                    } label: {
                        VehicleRow(vehicle: vehicle)
                    }
                    .foregroundStyle(.primary)
                }
                .onDelete { offsets in
                    for index in offsets { context.delete(vehicles[index]) }
                }
            }
            .navigationTitle("Vehicles")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        adding = true
                    } label: {
                        Label("Add vehicle", systemImage: "plus")
                    }
                }
            }
            .sheet(item: $editing) { vehicle in
                VehicleEditView(vehicle: vehicle)
            }
            .sheet(isPresented: $adding) {
                VehicleEditView(vehicle: nil)
            }
        }
    }
}

struct VehicleRow: View {
    let vehicle: Vehicle

    private var milesThisYear: Double {
        let year = Calendar.current.component(.year, from: Date.now)
        return (vehicle.trips ?? [])
            .filter { Calendar.current.component(.year, from: $0.startDate) == year }
            .reduce(0) { $0 + $1.miles }
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "car.fill")
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(vehicle.displayName).font(.headline)
                    if vehicle.isDefault {
                        Text("Default")
                            .font(.caption2.bold())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.accentColor.opacity(0.15), in: Capsule())
                    }
                }
                let details = [vehicle.makeModelYear, vehicle.licensePlate].filter { !$0.isEmpty }.joined(separator: " · ")
                if !details.isEmpty {
                    Text(details).font(.caption).foregroundStyle(.secondary)
                }
                if let category = vehicle.defaultCategory {
                    Text("Always logged as \(category.displayName)").font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            VStack(alignment: .trailing) {
                Text(milesThisYear.milesText).font(.subheadline.monospacedDigit())
                Text("this year").font(.caption2).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}

/// Add or edit a vehicle.
struct VehicleEditView: View {
    let vehicle: Vehicle?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var allVehicles: [Vehicle]

    @State private var name = ""
    @State private var make = ""
    @State private var modelName = ""
    @State private var year = Calendar.current.component(.year, from: Date.now)
    @State private var plate = ""
    @State private var odometerText = ""
    @State private var bluetoothName = ""
    @State private var isDefault = false
    @State private var alwaysCategory: TripCategory?
    @State private var bluetoothMessage: String?
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Vehicle") {
                    TextField("Nickname (e.g. Work truck)", text: $name)
                    TextField("Make (e.g. Toyota)", text: $make)
                    TextField("Model (e.g. Camry)", text: $modelName)
                    Stepper("Year: \(String(year))", value: $year, in: 1950...2100)
                    TextField("License plate", text: $plate)
                        .textInputAutocapitalization(.characters)
                    TextField("Odometer on January 1 (optional)", text: $odometerText)
                        .keyboardType(.numberPad)
                }

                Section {
                    TextField("Car Bluetooth / CarPlay name", text: $bluetoothName)
                    Button {
                        detectCar()
                    } label: {
                        Label("Use the car I'm connected to now", systemImage: "antenna.radiowaves.left.and.right")
                    }
                    if let bluetoothMessage {
                        Text(bluetoothMessage).font(.caption).foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Recognize this car")
                } footer: {
                    Text("Sit in the car with your iPhone connected to its Bluetooth or CarPlay and tap the button. After that, drives in this car are matched to it automatically.")
                }

                Section {
                    Toggle("Default vehicle", isOn: $isDefault)
                    Picker("Always log trips as", selection: $alwaysCategory) {
                        Text("Use normal rules").tag(TripCategory?.none)
                        ForEach(TripCategory.allCases) { category in
                            Text(category.displayName).tag(TripCategory?.some(category))
                        }
                    }
                } footer: {
                    Text("The default vehicle is used when the app can't tell which car you're in. “Always log trips as” is handy for a vehicle used only for work.")
                }
            }
            .navigationTitle(vehicle == nil ? "Add vehicle" : "Edit vehicle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(name.isEmpty && make.isEmpty && modelName.isEmpty)
                }
            }
            .onAppear(perform: load)
        }
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        guard let vehicle else {
            isDefault = allVehicles.isEmpty
            return
        }
        name = vehicle.name
        make = vehicle.make
        modelName = vehicle.modelName
        if vehicle.year > 0 { year = vehicle.year }
        plate = vehicle.licensePlate
        odometerText = vehicle.odometerAtYearStart.map { String(Int($0)) } ?? ""
        bluetoothName = vehicle.bluetoothName
        isDefault = vehicle.isDefault
        alwaysCategory = vehicle.defaultCategory
    }

    private func detectCar() {
        if let connected = VehicleDetector.connectedCarAudioName() {
            bluetoothName = connected
            bluetoothMessage = "Connected to “\(connected)”."
        } else {
            bluetoothMessage = "Your iPhone isn't playing through a car or Bluetooth device right now. Connect to the car (playing some audio helps) and try again, or type the name your iPhone shows under Settings › Bluetooth."
        }
    }

    private func save() {
        let target = vehicle ?? Vehicle(name: "")
        target.name = name.trimmingCharacters(in: .whitespaces)
        target.make = make.trimmingCharacters(in: .whitespaces)
        target.modelName = modelName.trimmingCharacters(in: .whitespaces)
        target.year = year
        target.licensePlate = plate.trimmingCharacters(in: .whitespaces)
        target.odometerAtYearStart = Double(odometerText.filter { $0.isNumber })
        target.bluetoothName = bluetoothName.trimmingCharacters(in: .whitespaces)
        target.defaultCategory = alwaysCategory
        if isDefault {
            for other in allVehicles where other !== target {
                other.isDefault = false
            }
        }
        target.isDefault = isDefault
        if vehicle == nil {
            context.insert(target)
        }
        dismiss()
    }
}
