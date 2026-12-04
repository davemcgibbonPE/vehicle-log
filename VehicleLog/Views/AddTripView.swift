import SwiftUI
import SwiftData
import CoreLocation

/// Add a trip by hand (for example one you forgot to track).
struct AddTripView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]

    @State private var startTime = Date.now.addingTimeInterval(-30 * 60)
    @State private var endTime = Date.now
    @State private var from = ""
    @State private var to = ""
    @State private var miles: Double = 0
    @State private var category: TripCategory = .business
    @State private var purpose = ""
    @State private var vehicle: Vehicle?

    var body: some View {
        NavigationStack {
            Form {
                Section("When") {
                    DatePicker("Start", selection: $startTime)
                    DatePicker("End", selection: $endTime, in: startTime...)
                }
                Section("Where") {
                    TextField("From (e.g. Home)", text: $from)
                    TextField("To (e.g. Acme Corp, 12 Main St)", text: $to)
                    LabeledContent("Miles") {
                        TextField("0.0", value: $miles, format: .number.precision(.fractionLength(1)))
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                }
                Section("Details") {
                    Picker("Category", selection: $category) {
                        ForEach(TripCategory.allCases) { option in
                            Label(option.displayName, systemImage: option.symbol).tag(option)
                        }
                    }
                    TextField(category == .business ? "Business purpose" : "Purpose (optional)", text: $purpose, axis: .vertical)
                    Picker("Vehicle", selection: $vehicle) {
                        Text("None").tag(Vehicle?.none)
                        ForEach(vehicles) { option in
                            Text(option.displayName).tag(Vehicle?.some(option))
                        }
                    }
                }
            }
            .navigationTitle("Add trip")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(miles <= 0)
                }
            }
            .onAppear {
                if vehicle == nil {
                    vehicle = vehicles.first { $0.isDefault } ?? vehicles.first
                }
            }
        }
    }

    private func save() {
        let nowhere = CLLocationCoordinate2D(latitude: 0, longitude: 0)
        let trip = Trip(startDate: startTime, endDate: max(endTime, startTime),
                        start: nowhere, end: nowhere, distanceMeters: miles * Units.metersPerMile)
        trip.startAddress = from
        trip.endAddress = to
        trip.category = category
        trip.purpose = purpose
        trip.vehicle = vehicle
        trip.isManualEntry = true
        trip.isReviewed = true
        trip.categoryReason = "Entered by hand."
        context.insert(trip)
        dismiss()
    }
}
