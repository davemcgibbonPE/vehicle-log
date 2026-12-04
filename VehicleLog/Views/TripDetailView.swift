import SwiftUI
import SwiftData
import MapKit

/// One trip: map, category, purpose, vehicle, times and miles. Everything is editable.
struct TripDetailView: View {
    @Bindable var trip: Trip
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @State private var confirmingDelete = false

    var body: some View {
        Form {
            if trip.hasLocation {
                Section {
                    TripMapView(trip: trip)
                        .frame(height: 220)
                        .listRowInsets(EdgeInsets())
                }
            }

            Section {
                Picker("Category", selection: categoryBinding) {
                    ForEach(TripCategory.allCases) { category in
                        Label(category.displayName, systemImage: category.symbol).tag(category)
                    }
                }
                TextField(trip.category == .business ? "Business purpose (the IRS needs this)" : "Purpose (optional)",
                          text: $trip.purpose, axis: .vertical)
                Toggle("Reviewed", isOn: $trip.isReviewed)
            } header: {
                Text("Category")
            } footer: {
                if !trip.categoryReason.isEmpty {
                    Text("Why: \(trip.categoryReason)")
                }
            }

            Section("Trip") {
                Picker("Vehicle", selection: $trip.vehicle) {
                    Text("None").tag(Vehicle?.none)
                    ForEach(vehicles) { vehicle in
                        Text(vehicle.displayName).tag(Vehicle?.some(vehicle))
                    }
                }
                DatePicker("Start", selection: $trip.startDate)
                DatePicker("End", selection: $trip.endDate, in: trip.startDate...)
                LabeledContent("Miles") {
                    TextField("Miles", value: milesBinding, format: .number.precision(.fractionLength(1)))
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                }
                TextField("From", text: $trip.startAddress)
                TextField("To", text: $trip.endAddress)
            }

            Section("Deduction estimate") {
                LabeledContent("IRS rate", value: trip.category.isDeductible ? String(format: "$%.3f per mile", trip.rate) : "Not deductible")
                LabeledContent("Estimated deduction", value: trip.deduction.dollarsText)
            }

            Section("Notes") {
                TextField("Notes", text: $trip.notes, axis: .vertical)
            }

            Section {
                Button("Delete trip", role: .destructive) {
                    confirmingDelete = true
                }
            }
        }
        .navigationTitle(trip.startDate.formatted(date: .abbreviated, time: .omitted))
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Delete this trip?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                dismiss()
                context.delete(trip)
            }
        }
    }

    private var categoryBinding: Binding<TripCategory> {
        Binding(
            get: { trip.category },
            set: { newValue in
                trip.category = newValue
                trip.isReviewed = true
                trip.categoryReason = "You chose this category."
            }
        )
    }

    private var milesBinding: Binding<Double> {
        Binding(get: { trip.miles }, set: { trip.miles = max(0, $0) })
    }
}

/// Map showing the route with start and end pins.
struct TripMapView: View {
    let trip: Trip

    var body: some View {
        let route = trip.routeCoordinates
        let line = route.count >= 2 ? route : [trip.startCoordinate, trip.endCoordinate]
        Map {
            MapPolyline(coordinates: line)
                .stroke(.blue, lineWidth: 4)
            Marker("Start", systemImage: "flag.fill", coordinate: trip.startCoordinate)
                .tint(.green)
            Marker("End", systemImage: "flag.checkered", coordinate: trip.endCoordinate)
                .tint(.red)
        }
    }
}
