import Foundation
import Observation

/// Builds the diary report from the local cache and exports it to a PDF.
@MainActor
@Observable
final class PDFExportPreviewViewModel {
    private(set) var report: DiaryReport
    /// Set after a successful export; presents the share sheet.
    var exportedFile: PDFDocumentFile?
    private(set) var exportFailed = false

    @ObservationIgnored private let store: LocalStore

    init(dependencies: AppDependencies) {
        self.store = dependencies.store
        self.report = Self.makeReport(store: dependencies.store)
    }

    func reload() {
        report = Self.makeReport(store: store)
    }

    /// Renders the report to A4 pages and hands the file to the share sheet.
    func exportPDF() {
        if let url = PDFExporter.write(report: report) {
            exportedFile = PDFDocumentFile(url: url)
            exportFailed = false
        } else {
            exportFailed = true
        }
    }

    private static func makeReport(store: LocalStore) -> DiaryReport {
        DiaryReport(
            profile: store.profile(),
            episodes: store.episodes(),
            checkIns: store.checkIns(),
            customTriggers: store.customTriggers(includeBuiltIn: true)
        )
    }
}
