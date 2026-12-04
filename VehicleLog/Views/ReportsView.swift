import SwiftUI
import SwiftData

/// Pick a period and vehicle, see the totals, and export a PDF or CSV.
struct ReportsView: View {
    @Query(sort: \Trip.startDate) private var trips: [Trip]
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @AppStorage(AppSettings.Key.driverName) private var driverName = ""

    enum Period: String, CaseIterable, Identifiable {
        case thisYear = "This year"
        case lastYear = "Last year"
        case thisMonth = "This month"
        case lastMonth = "Last month"
        case custom = "Custom dates"
        var id: String { rawValue }
    }

    enum ExportKind {
        case pdf, csv
    }

    @State private var period: Period = .thisYear
    @State private var customStart = Calendar.current.date(byAdding: .month, value: -1, to: Date.now) ?? Date.now
    @State private var customEnd = Date.now
    @State private var vehicleFilter: Vehicle?
    @State private var deductibleOnly = false
    @State private var exportFile: ExportFile?
    @State private var errorMessage: String?

    var body: some View {
        let report = makeReport()
        return NavigationStack {
            Form {
                Section("Report") {
                    Picker("Period", selection: $period) {
                        ForEach(Period.allCases) { option in
                            Text(option.rawValue).tag(option)
                        }
                    }
                    if period == .custom {
                        DatePicker("From", selection: $customStart, displayedComponents: .date)
                        DatePicker("To", selection: $customEnd, in: customStart..., displayedComponents: .date)
                    }
                    Picker("Vehicle", selection: $vehicleFilter) {
                        Text("All vehicles").tag(Vehicle?.none)
                        ForEach(vehicles) { vehicle in
                            Text(vehicle.displayName).tag(Vehicle?.some(vehicle))
                        }
                    }
                    Toggle("Only deductible trips", isOn: $deductibleOnly)
                }

                Section {
                    LabeledContent("Trips", value: "\(report.trips.count)")
                    LabeledContent("Total miles", value: report.totalMiles.milesText)
                    ForEach(report.categoryTotals) { total in
                        LabeledContent {
                            VStack(alignment: .trailing) {
                                Text(total.miles.milesText)
                                if total.deduction > 0 {
                                    Text(total.deduction.dollarsText)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        } label: {
                            Label(total.category.displayName, systemImage: total.category.symbol)
                                .foregroundStyle(total.category.color)
                        }
                    }
                    LabeledContent("Business use", value: String(format: "%.1f%%", report.businessUsePercent))
                    LabeledContent("Estimated deduction") {
                        Text(report.totalDeduction.dollarsText).bold()
                    }
                } header: {
                    Text("Summary · \(report.periodText)")
                }

                Section {
                    Button {
                        export(report, as: .pdf)
                    } label: {
                        Label("Export PDF report", systemImage: "doc.richtext")
                    }
                    Button {
                        export(report, as: .csv)
                    } label: {
                        Label("Export CSV spreadsheet", systemImage: "tablecells")
                    }
                    if report.missingPurposeCount > 0 {
                        Label("\(report.missingPurposeCount) business trip(s) have no business purpose. The IRS expects one for every business trip. Open the trip to add it.",
                              systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                    if driverName.isEmpty {
                        Text("Tip: add your name in Settings so it prints on the report.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Export")
                } footer: {
                    Text("Deductions use the IRS standard mileage rate for each trip's year. This is an estimate to help with your records, not tax advice.")
                }
            }
            .navigationTitle("Reports")
            .sheet(item: $exportFile) { file in
                ShareSheet(url: file.url)
            }
            .alert("Couldn't create the report", isPresented: showingError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private var showingError: Binding<Bool> {
        Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
    }

    /// Start (included) and end (not included) of the chosen period.
    private var dateRange: (start: Date, end: Date) {
        let calendar = Calendar.current
        let now = Date.now
        func interval(_ component: Calendar.Component, offset: Int) -> (Date, Date) {
            let reference = calendar.date(byAdding: component, value: offset, to: now) ?? now
            let found = calendar.dateInterval(of: component, for: reference) ?? DateInterval(start: now, duration: 0)
            return (found.start, found.end)
        }
        switch period {
        case .thisYear: return interval(.year, offset: 0)
        case .lastYear: return interval(.year, offset: -1)
        case .thisMonth: return interval(.month, offset: 0)
        case .lastMonth: return interval(.month, offset: -1)
        case .custom:
            let start = calendar.startOfDay(for: customStart)
            let endDay = calendar.startOfDay(for: max(customEnd, customStart))
            let end = calendar.date(byAdding: .day, value: 1, to: endDay) ?? endDay
            return (start, end)
        }
    }

    private func makeReport() -> MileageReport {
        let range = dateRange
        let selectedID = vehicleFilter?.persistentModelID
        let selected = trips.filter { trip in
            trip.startDate >= range.start && trip.startDate < range.end
                && (selectedID == nil || trip.vehicle?.persistentModelID == selectedID)
                && (!deductibleOnly || trip.category.isDeductible)
        }
        return MileageReport(trips: selected,
                             startDate: range.start,
                             endDate: range.end.addingTimeInterval(-1),
                             vehicleFilterName: vehicleFilter?.displayName,
                             driverName: driverName)
    }

    private func export(_ report: MileageReport, as kind: ExportKind) {
        do {
            let url = try kind == .pdf ? ReportExporter.pdf(for: report) : ReportExporter.csv(for: report)
            exportFile = ExportFile(url: url)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
