import SwiftUI
import SwiftData
import CoreLocation

struct SettingsView: View {
    @EnvironmentObject private var tracker: TripTracker
    @Environment(\.modelContext) private var context

    @AppStorage(AppSettings.Key.driverName) private var driverName = ""
    @AppStorage(AppSettings.Key.useWorkHoursRule) private var useWorkHoursRule = true
    @AppStorage(AppSettings.Key.workdays) private var workdays = AppSettings.defaultWorkdays
    @AppStorage(AppSettings.Key.workStartHour) private var workStartHour = 8
    @AppStorage(AppSettings.Key.workEndHour) private var workEndHour = 18
    @AppStorage(AppSettings.Key.workHoursCategory) private var workHoursCategory: TripCategory = .business
    @AppStorage(AppSettings.Key.otherHoursCategory) private var otherHoursCategory: TripCategory = .personal
    @AppStorage(AppSettings.Key.minimumTripMiles) private var minimumTripMiles = 0.5
    @AppStorage(AppSettings.Key.stopMinutes) private var stopMinutes = 3
    @AppStorage(AppSettings.Key.notifyAfterTrip) private var notifyAfterTrip = true
    @AppStorage(AppSettings.Key.useCustomRates) private var useCustomRates = false
    @AppStorage(AppSettings.Key.customBusinessRate) private var customBusinessRate = 0.725
    @AppStorage(AppSettings.Key.customMedicalRate) private var customMedicalRate = 0.205
    @AppStorage(AppSettings.Key.customCharityRate) private var customCharityRate = 0.14

    @State private var confirmingDeleteAll = false
    @State private var sampleMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                trackingSection
                categoriesSection
                reportSection
                ratesSection
                tryItSection
                Section("About") {
                    LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0")
                }
            }
            .navigationTitle("Settings")
            .confirmationDialog("Delete every trip?", isPresented: $confirmingDeleteAll, titleVisibility: .visible) {
                Button("Delete all trips", role: .destructive) {
                    SampleData.deleteAllTrips(in: context)
                    sampleMessage = "All trips deleted."
                }
            } message: {
                Text("This can't be undone. Vehicles and saved places are kept.")
            }
        }
    }

    // MARK: Sections

    private var trackingSection: some View {
        Section {
            Toggle("Automatic trip tracking", isOn: Binding(get: { tracker.isEnabled }, set: { tracker.setEnabled($0) }))
            LabeledContent("Location permission", value: permissionText)
            Toggle("Notify me after each trip", isOn: $notifyAfterTrip)
            Stepper(value: $minimumTripMiles, in: 0.1...5, step: 0.1) {
                Text("Ignore trips under \(String(format: "%.1f", minimumTripMiles)) mi")
            }
            Stepper(value: $stopMinutes, in: 1...15) {
                Text("End a trip after \(stopMinutes) min stopped")
            }
        } header: {
            Text("Trip tracking")
        } footer: {
            Text("For best results, allow location “Always”. Trips start once you're going faster than about 15 mph and end when you've been stopped for the time above.")
        }
    }

    private var categoriesSection: some View {
        Section {
            NavigationLink {
                PlacesView()
            } label: {
                Label("Saved places", systemImage: "mappin.and.ellipse")
            }
            Toggle("Use work hours", isOn: $useWorkHoursRule)
            if useWorkHoursRule {
                WorkdayPicker(workdays: $workdays)
                Stepper(value: $workStartHour, in: 0...23) {
                    Text("Work starts: \(hourText(workStartHour))")
                }
                Stepper(value: $workEndHour, in: 1...24) {
                    Text("Work ends: \(hourText(workEndHour))")
                }
                Picker("During work hours", selection: $workHoursCategory) {
                    ForEach(TripCategory.allCases) { Text($0.displayName).tag($0) }
                }
                Picker("Other times", selection: $otherHoursCategory) {
                    ForEach(TripCategory.allCases) { Text($0.displayName).tag($0) }
                }
            } else {
                Picker("Default category", selection: $otherHoursCategory) {
                    ForEach(TripCategory.allCases) { Text($0.displayName).tag($0) }
                }
            }
        } header: {
            Text("Automatic categories")
        } footer: {
            Text("Each new trip is categorized for you, using the first rule that fits: 1) the vehicle's “always log as” setting, 2) Home ↔ Work is Commute, 3) trips to or from a saved place use that place's category, 4) work hours, 5) the default. You can always change a trip afterwards.")
        }
    }

    private var reportSection: some View {
        Section {
            TextField("Your name", text: $driverName)
                .textContentType(.name)
        } header: {
            Text("Reports")
        } footer: {
            Text("Printed at the top of PDF reports.")
        }
    }

    private var ratesSection: some View {
        Section {
            let latest = MileageRates.forYearIgnoringCustom(MileageRates.latestPublishedYear)
            LabeledContent("\(String(MileageRates.latestPublishedYear)) IRS rates",
                           value: String(format: "%.1f¢ / %.1f¢ / %.0f¢", latest.business * 100, latest.medical * 100, latest.charity * 100))
            Toggle("Use my own rates", isOn: $useCustomRates)
            if useCustomRates {
                rateField("Business $/mi", value: $customBusinessRate)
                rateField("Medical $/mi", value: $customMedicalRate)
                rateField("Charity $/mi", value: $customCharityRate)
            }
            if let url = URL(string: "https://www.irs.gov/tax-professionals/standard-mileage-rates") {
                Link("IRS standard mileage rates", destination: url)
            }
        } header: {
            Text("IRS mileage rates")
        } footer: {
            Text("Business / medical / charity, per mile. The app uses the IRS rate for each trip's year. Turn on “Use my own rates” to override them, for example with your employer's reimbursement rate.")
        }
    }

    private var tryItSection: some View {
        Section {
            Button("Add sample trips") {
                SampleData.addSampleTrips(to: context)
                sampleMessage = "Added two weeks of sample trips. Have a look in the Trips tab."
            }
            Button("Delete all trips", role: .destructive) {
                confirmingDeleteAll = true
            }
            if let sampleMessage {
                Text(sampleMessage).font(.caption).foregroundStyle(.secondary)
            }
        } header: {
            Text("Try it out")
        } footer: {
            Text("Sample trips are made-up drives around Austin, TX, so you can try the app in the Simulator.")
        }
    }

    // MARK: Helpers

    private func rateField(_ title: String, value: Binding<Double>) -> some View {
        LabeledContent(title) {
            TextField(title, value: value, format: .number.precision(.fractionLength(3)))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
        }
    }

    private var permissionText: String {
        switch tracker.authorization {
        case .authorizedAlways: return "Always ✓"
        case .authorizedWhenInUse: return "While using app"
        case .denied: return "Denied"
        case .restricted: return "Restricted"
        case .notDetermined: return "Not asked yet"
        @unknown default: return "Unknown"
        }
    }

    private func hourText(_ hour: Int) -> String {
        if hour == 24 { return "midnight" }
        var components = DateComponents()
        components.hour = hour
        components.minute = 0
        let date = Calendar.current.date(from: components) ?? Date.now
        return date.formatted(date: .omitted, time: .shortened)
    }
}

/// Seven round buttons, one for each day of the week.
struct WorkdayPicker: View {
    @Binding var workdays: String

    var body: some View {
        let selected = AppSettings.parseWorkdays(workdays)
        let symbols = Calendar.current.veryShortWeekdaySymbols  // starts with Sunday
        HStack(spacing: 6) {
            ForEach(1...7, id: \.self) { day in
                let isOn = selected.contains(day)
                Button {
                    var updated = selected
                    if isOn { updated.remove(day) } else { updated.insert(day) }
                    workdays = AppSettings.formatWorkdays(updated)
                } label: {
                    Text(symbols[day - 1])
                        .font(.subheadline.bold())
                        .frame(width: 34, height: 34)
                        .background(isOn ? Color.accentColor : Color.secondary.opacity(0.15), in: Circle())
                        .foregroundStyle(isOn ? Color.white : Color.primary)
                }
                .buttonStyle(.borderless)
                .frame(maxWidth: .infinity)
            }
        }
    }
}
