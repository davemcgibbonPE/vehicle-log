import UIKit

/// Turns a MileageReport into files you can email, print or save: a PDF and a CSV spreadsheet.
///
/// The IRS expects a mileage log to show, for each business trip: the date, where you went,
/// the business purpose and the miles driven, plus total miles for the year.
/// See IRS Publication 463, chapter 5 ("Recordkeeping").
enum ReportExporter {
    enum ExportError: LocalizedError {
        case noTrips
        var errorDescription: String? { "There are no trips in this period." }
    }

    // MARK: CSV

    static func csv(for report: MileageReport) throws -> URL {
        guard !report.trips.isEmpty else { throw ExportError.noTrips }
        var rows: [[String]] = [[
            "Date", "Start time", "End time", "Vehicle", "License plate", "Category",
            "Business purpose", "From", "To", "Miles", "Rate ($/mi)", "Deduction ($)", "Notes",
        ]]
        for trip in report.trips {
            rows.append([
                dayFormatter.string(from: trip.startDate),
                timeFormatter.string(from: trip.startDate),
                timeFormatter.string(from: trip.endDate),
                trip.vehicle?.displayName ?? "",
                trip.vehicle?.licensePlate ?? "",
                trip.category.displayName,
                trip.purpose,
                trip.startAddress,
                trip.endAddress,
                String(format: "%.1f", trip.miles),
                String(format: "%.3f", trip.rate),
                String(format: "%.2f", trip.deduction),
                trip.notes,
            ])
        }
        rows.append([])
        rows.append(["Total", "", "", "", "", "", "", "", "",
                     String(format: "%.1f", report.totalMiles), "",
                     String(format: "%.2f", report.totalDeduction), ""])
        for total in report.categoryTotals {
            rows.append(["\(total.category.displayName) total", "", "", "", "", "", "", "", "",
                         String(format: "%.1f", total.miles), "",
                         String(format: "%.2f", total.deduction), ""])
        }

        let text = rows.map { $0.map(escapeCSV).joined(separator: ",") }.joined(separator: "\r\n")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(report.fileBaseName + ".csv")
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private static func escapeCSV(_ value: String) -> String {
        let needsQuotes = value.contains(",") || value.contains("\"") || value.contains("\n") || value.contains("\r")
        guard needsQuotes else { return value }
        return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    // MARK: PDF

    static func pdf(for report: MileageReport) throws -> URL {
        guard !report.trips.isEmpty else { throw ExportError.noTrips }
        let pageRect = CGRect(x: 0, y: 0, width: 792, height: 612)  // US Letter, landscape
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [
            kCGPDFContextTitle as String: "Vehicle Mileage Log",
            kCGPDFContextCreator as String: "Vehicle Log",
        ]
        let renderer = UIGraphicsPDFRenderer(bounds: pageRect, format: format)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(report.fileBaseName + ".pdf")
        try renderer.writePDF(to: url) { context in
            let writer = PDFReportWriter(context: context, page: pageRect, report: report)
            writer.draw()
        }
        return url
    }

    static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "h:mm a"
        return formatter
    }()

    static let shortDayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "MMM d, yyyy"
        return formatter
    }()
}

/// Draws the PDF pages one line at a time.
private final class PDFReportWriter {
    private struct Column {
        let title: String
        let width: CGFloat
        let alignRight: Bool
    }

    private let context: UIGraphicsPDFRendererContext
    private let page: CGRect
    private let report: MileageReport
    private let margin: CGFloat = 36
    private var y: CGFloat = 0
    private var pageNumber = 0

    // Widths add up to 720 = page width minus margins.
    private let columns: [Column] = [
        Column(title: "Date", width: 62, alignRight: false),
        Column(title: "Time", width: 78, alignRight: false),
        Column(title: "Vehicle", width: 84, alignRight: false),
        Column(title: "Category", width: 60, alignRight: false),
        Column(title: "Business purpose", width: 150, alignRight: false),
        Column(title: "From → To", width: 174, alignRight: false),
        Column(title: "Miles", width: 50, alignRight: true),
        Column(title: "Deduction", width: 62, alignRight: true),
    ]

    init(context: UIGraphicsPDFRendererContext, page: CGRect, report: MileageReport) {
        self.context = context
        self.page = page
        self.report = report
    }

    private var contentWidth: CGFloat { page.width - margin * 2 }
    private var bottomLimit: CGFloat { page.height - margin - 18 }

    func draw() {
        startNewPage()
        drawTitle()
        drawSummary()
        drawTableHeader()
        for (index, trip) in report.trips.enumerated() {
            drawRow(for: trip, shaded: index % 2 == 1)
        }
        drawTotalRow()
        drawCertification()
    }

    // MARK: Pages

    private func startNewPage() {
        context.beginPage()
        pageNumber += 1
        y = margin
        let footer = "Vehicle Log · Uses IRS standard mileage rates · Estimate only, not tax advice · Page \(pageNumber)"
        drawText(footer, in: CGRect(x: margin, y: page.height - margin, width: contentWidth, height: 12),
                 font: .systemFont(ofSize: 7.5), color: .gray, alignment: .center)
    }

    private func makeRoom(for height: CGFloat, repeatTableHeader: Bool) {
        if y + height > bottomLimit {
            startNewPage()
            if repeatTableHeader { drawTableHeader() }
        }
    }

    // MARK: Sections

    private func drawTitle() {
        drawText("Vehicle Mileage Log", in: CGRect(x: margin, y: y, width: 400, height: 26),
                 font: .boldSystemFont(ofSize: 20))
        drawText("Prepared \(Date.now.formatted(date: .long, time: .omitted))",
                 in: CGRect(x: page.width - margin - 240, y: y + 6, width: 240, height: 14),
                 font: .systemFont(ofSize: 9), color: .darkGray, alignment: .right)
        y += 30

        var lines = [
            "Driver: \(report.driverName.isEmpty ? "________________________" : report.driverName)",
            "Period: \(report.periodText)",
        ]
        if let filter = report.vehicleFilterName { lines.append("Vehicle filter: \(filter)") }
        for vehicle in report.vehicles {
            var parts = [vehicle.displayName]
            if !vehicle.makeModelYear.isEmpty && vehicle.makeModelYear != vehicle.displayName {
                parts.append(vehicle.makeModelYear)
            }
            if !vehicle.licensePlate.isEmpty { parts.append("Plate \(vehicle.licensePlate)") }
            if let odometer = vehicle.odometerAtYearStart {
                parts.append("Odometer on Jan 1: \(Int(odometer).formatted())")
            }
            lines.append("Vehicle: " + parts.joined(separator: " · "))
        }
        for line in lines {
            drawText(line, in: CGRect(x: margin, y: y, width: contentWidth, height: 14), font: .systemFont(ofSize: 10))
            y += 14
        }
        y += 8
    }

    private func drawSummary() {
        let widths: [CGFloat] = [130, 60, 80, 90, 110]
        let titles = ["Category", "Trips", "Miles", "IRS rate", "Deduction"]
        let rowHeight: CGFloat = 15
        let tableWidth = widths.reduce(0, +)

        fill(CGRect(x: margin, y: y, width: tableWidth, height: rowHeight), color: UIColor(white: 0.88, alpha: 1))
        drawCells(titles, widths: widths, rowHeight: rowHeight, font: .boldSystemFont(ofSize: 9))
        y += rowHeight

        for total in report.categoryTotals {
            let averageRate = total.miles > 0 ? total.deduction / total.miles : 0
            drawCells([
                total.category.displayName,
                "\(total.tripCount)",
                String(format: "%.1f", total.miles),
                total.category.isDeductible ? String(format: "$%.3f/mi", averageRate) : "not deductible",
                total.deduction.dollarsText,
            ], widths: widths, rowHeight: rowHeight, font: .systemFont(ofSize: 9))
            y += rowHeight
        }
        line(from: CGPoint(x: margin, y: y), to: CGPoint(x: margin + tableWidth, y: y))
        drawCells([
            "Total", "\(report.trips.count)", String(format: "%.1f", report.totalMiles), "", report.totalDeduction.dollarsText,
        ], widths: widths, rowHeight: rowHeight, font: .boldSystemFont(ofSize: 9))
        y += rowHeight + 4
        drawText(String(format: "Business use: %.1f%% of miles driven in this period.", report.businessUsePercent),
                 in: CGRect(x: margin, y: y, width: contentWidth, height: 14), font: .systemFont(ofSize: 9), color: .darkGray)
        y += 22
    }

    private func drawTableHeader() {
        let height: CGFloat = 16
        fill(CGRect(x: margin, y: y, width: contentWidth, height: height), color: UIColor(white: 0.88, alpha: 1))
        var x = margin
        for column in columns {
            drawText(column.title, in: CGRect(x: x + 3, y: y + 3, width: column.width - 6, height: height),
                     font: .boldSystemFont(ofSize: 8.5), alignment: column.alignRight ? .right : .left)
            x += column.width
        }
        y += height
    }

    private func drawRow(for trip: Trip, shaded: Bool) {
        let height: CGFloat = 30
        makeRoom(for: height, repeatTableHeader: true)
        if shaded {
            fill(CGRect(x: margin, y: y, width: contentWidth, height: height), color: UIColor(white: 0.96, alpha: 1))
        }
        let timeText = "\(ReportExporter.timeFormatter.string(from: trip.startDate)) – \(ReportExporter.timeFormatter.string(from: trip.endDate))"
        let values = [
            ReportExporter.shortDayFormatter.string(from: trip.startDate),
            timeText,
            trip.vehicle?.displayName ?? "—",
            trip.category.displayName,
            trip.purpose.isEmpty ? (trip.category == .business ? "(purpose needed)" : "") : trip.purpose,
            "\(trip.fromText) → \(trip.toText)",
            String(format: "%.1f", trip.miles),
            trip.category.isDeductible ? trip.deduction.dollarsText : "—",
        ]
        var x = margin
        for (column, value) in zip(columns, values) {
            drawText(value, in: CGRect(x: x + 3, y: y + 3, width: column.width - 6, height: height - 4),
                     font: .systemFont(ofSize: 8), alignment: column.alignRight ? .right : .left)
            x += column.width
        }
        y += height
    }

    private func drawTotalRow() {
        makeRoom(for: 20, repeatTableHeader: false)
        line(from: CGPoint(x: margin, y: y), to: CGPoint(x: margin + contentWidth, y: y))
        let milesX = margin + columns.dropLast(2).reduce(0) { $0 + $1.width }
        drawText("Totals", in: CGRect(x: margin + 3, y: y + 4, width: 200, height: 14), font: .boldSystemFont(ofSize: 9))
        drawText(String(format: "%.1f", report.totalMiles),
                 in: CGRect(x: milesX + 3, y: y + 4, width: columns[6].width - 6, height: 14),
                 font: .boldSystemFont(ofSize: 9), alignment: .right)
        drawText(report.totalDeduction.dollarsText,
                 in: CGRect(x: milesX + columns[6].width + 3, y: y + 4, width: columns[7].width - 6, height: 14),
                 font: .boldSystemFont(ofSize: 9), alignment: .right)
        y += 30
    }

    private func drawCertification() {
        makeRoom(for: 80, repeatTableHeader: false)
        let statement = "I certify that this log was kept at or near the time of each trip and is true and accurate to the best of my knowledge."
        drawText(statement, in: CGRect(x: margin, y: y, width: contentWidth, height: 14), font: .italicSystemFont(ofSize: 9))
        y += 40
        line(from: CGPoint(x: margin, y: y), to: CGPoint(x: margin + 260, y: y))
        line(from: CGPoint(x: margin + 320, y: y), to: CGPoint(x: margin + 480, y: y))
        drawText("Signature", in: CGRect(x: margin, y: y + 3, width: 260, height: 12), font: .systemFont(ofSize: 8), color: .darkGray)
        drawText("Date", in: CGRect(x: margin + 320, y: y + 3, width: 160, height: 12), font: .systemFont(ofSize: 8), color: .darkGray)
        y += 20
    }

    // MARK: Drawing helpers

    private func drawCells(_ values: [String], widths: [CGFloat], rowHeight: CGFloat, font: UIFont) {
        var x = margin
        for (index, value) in values.enumerated() where index < widths.count {
            drawText(value, in: CGRect(x: x + 4, y: y + 2, width: widths[index] - 8, height: rowHeight),
                     font: font, alignment: index == 0 ? .left : .right)
            x += widths[index]
        }
    }

    private func drawText(_ text: String, in rect: CGRect, font: UIFont,
                          color: UIColor = .black, alignment: NSTextAlignment = .left) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = alignment
        paragraph.lineBreakMode = .byWordWrapping
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: paragraph,
        ]
        (text as NSString).draw(with: rect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine],
                                attributes: attributes, context: nil)
    }

    private func fill(_ rect: CGRect, color: UIColor) {
        context.cgContext.setFillColor(color.cgColor)
        context.cgContext.fill(rect)
    }

    private func line(from start: CGPoint, to end: CGPoint) {
        let cg = context.cgContext
        cg.setStrokeColor(UIColor.darkGray.cgColor)
        cg.setLineWidth(0.5)
        cg.move(to: start)
        cg.addLine(to: end)
        cg.strokePath()
    }
}
