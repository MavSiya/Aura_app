import SwiftUI
import UIKit

/// Identifiable wrapper so the share sheet can be presented with `.sheet(item:)`.
struct PDFDocumentFile: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}

enum PDFExporter {

    /// Renders `DiaryReportDocument` into a paginated A4 PDF in the temp
    /// directory and returns its URL.
    @MainActor
    static func write(report: DiaryReport) -> URL? {
        // A4 at 72dpi.
        let pageSize = CGSize(width: 595, height: 842)
        let margin: CGFloat = 24
        let contentWidth = pageSize.width - margin * 2

        let renderer = ImageRenderer(
            content: DiaryReportDocument(report: report)
                .frame(width: contentWidth)
                .environment(\.colorScheme, .light)
        )
        renderer.proposedSize = ProposedViewSize(width: contentWidth, height: nil)

        guard let image = renderer.uiImage else { return nil }

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("Aura-Migraine-Diary.pdf")

        let pdfRenderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: pageSize))
        do {
            try pdfRenderer.writePDF(to: url) { context in
                // Slice the tall rendering into page-height bands.
                let scale = contentWidth / image.size.width
                let scaledHeight = image.size.height * scale
                let usableHeight = pageSize.height - margin * 2
                let pageCount = max(1, Int(ceil(scaledHeight / usableHeight)))

                for page in 0..<pageCount {
                    context.beginPage()
                    let offset = -CGFloat(page) * usableHeight
                    image.draw(in: CGRect(
                        x: margin,
                        y: margin + offset,
                        width: contentWidth,
                        height: scaledHeight
                    ))
                }
            }
        } catch {
            return nil
        }

        return url
    }
}

/// `UIActivityViewController` bridge for sharing the generated file.
struct ShareSheet: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
