import SwiftUI
import UIKit

/// A file that's ready to share.
struct ExportFile: Identifiable {
    let id = UUID()
    let url: URL
}

/// The standard iOS share sheet (Mail, Messages, Save to Files, Print, AirDrop...).
struct ShareSheet: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
