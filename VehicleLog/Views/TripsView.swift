import SwiftUI
import SwiftData

/// The main list of trips, grouped by day. Swipe right for Business, left for Personal.
struct TripsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Trip.startDate, order: .reverse) private var trips: [Trip]
    @State private var showingAddTrip = false
    @State private var filter: Filter = .all

    enum Filter: String, CaseIterable, Identifiable {
        case all = "All trips"
        case toReview = "To review"
        var id: String { rawValue }
    }

    private struct DayGroup: Identifiable {
        let day: Date
        let trips: [Trip]
        var id: Date { day }
    }

    private var visibleTrips: [Trip] {
        filter == .all ? trips : trips.filter { !$0.isReviewed }
    }

    private var dayGroups: [DayGroup] {
        let grouped = Dictionary(grouping: visibleTrips) { Calendar.current.startOfDay(for: $0.startDate) }
        return grouped.keys.sorted(by: >).map { DayGroup(day: $0, trips: grouped[$0] ?? []) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TrackingStatusCard()
                }

                Section {
                    Picker("Show", selection: $filter) {
                        ForEach(Filter.allCases) { option in
                            Text(option.rawValue).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)
                } footer: {
                    Text("Tip: swipe a trip right for Business, left for Personal.")
                }

                if visibleTrips.isEmpty {
                    ContentUnavailableView(
                        filter == .all ? "No trips yet" : "All caught up",
                        systemImage: filter == .all ? "car" : "checkmark.circle",
                        description: Text(filter == .all
                            ? "Add your vehicle, turn on auto-tracking, and go for a drive. You can also tap + to add a trip by hand, or add sample trips in Settings."
                            : "Every trip has been reviewed.")
                    )
                }

                ForEach(dayGroups) { group in
                    Section {
                        ForEach(group.trips) { trip in
                            NavigationLink(value: trip) {
                                TripRow(trip: trip)
                            }
                            .swipeActions(edge: .leading, allowsFullSwipe: true) {
                                Button {
                                    set(trip, to: .business)
                                } label: {
                                    Label("Business", systemImage: TripCategory.business.symbol)
                                }
                                .tint(.blue)
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button(role: .destructive) {
                                    context.delete(trip)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                                Button {
                                    set(trip, to: .personal)
                                } label: {
                                    Label("Personal", systemImage: TripCategory.personal.symbol)
                                }
                                .tint(.gray)
                            }
                        }
                    } header: {
                        HStack {
                            Text(group.day.formatted(.dateTime.weekday(.wide).month().day()))
                            Spacer()
                            Text(group.trips.reduce(0) { $0 + $1.miles }.milesText)
                        }
                    }
                }
            }
            .navigationTitle("Trips")
            .navigationDestination(for: Trip.self) { trip in
                TripDetailView(trip: trip)
            }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingAddTrip = true
                    } label: {
                        Label("Add trip", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingAddTrip) {
                AddTripView()
            }
        }
    }

    private func set(_ trip: Trip, to category: TripCategory) {
        trip.category = category
        trip.isReviewed = true
        trip.categoryReason = "You chose this category."
    }
}

struct TripRow: View {
    let trip: Trip

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: trip.category.symbol)
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(trip.category.color, in: RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 2) {
                Text(trip.toText)
                    .font(.headline)
                    .lineLimit(1)
                Text("from \(trip.fromText)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text(detailLine)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            VStack(alignment: .trailing, spacing: 2) {
                Text(trip.miles.milesText)
                    .font(.headline.monospacedDigit())
                if !trip.isReviewed {
                    Text("Review")
                        .font(.caption2.bold())
                        .foregroundStyle(.orange)
                }
            }
        }
        .padding(.vertical, 2)
    }

    private var detailLine: String {
        var parts = [trip.startDate.formatted(date: .omitted, time: .shortened), trip.category.displayName]
        if let vehicle = trip.vehicle { parts.append(vehicle.displayName) }
        return parts.joined(separator: " · ")
    }
}
