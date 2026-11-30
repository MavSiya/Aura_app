import SwiftUI

/// Print-style diary report. The same document view is rendered off-screen
/// to produce the shareable PDF.
struct PDFExportPreviewView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppDependencies.self) private var dependencies
    @State private var viewModel: PDFExportPreviewViewModel

    init(viewModel: PDFExportPreviewViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        NavigationStack {
            ScreenScaffold {
                AppHeader(title: "Migraine Diary Report", subtitle: viewModel.report.rangeCaption) {
                    exportButton
                }
            } content: {
                if viewModel.exportFailed {
                    Text("The PDF couldn't be created. Please try again.")
                        .font(.auraFootnote)
                        .foregroundStyle(Theme.Palette.high)
                }
                DiaryReportDocument(report: viewModel.report)
                    .padding(.top, 4)
            } bottom: {
                EmptyView()
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .font(.auraSubheadStrong)
                        .foregroundStyle(Theme.Palette.brand)
                }
            }
            .sheet(item: $viewModel.exportedFile) { file in
                ShareSheet(url: file.url)
            }
            .task(id: dependencies.store.revision) { viewModel.reload() }
        }
    }

    private var exportButton: some View {
        Button {
            viewModel.exportPDF()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "arrow.down.circle")
                    .font(.system(size: 13, weight: .semibold))
                Text("Export PDF")
                    .font(.auraFootnoteStrong)
            }
            .foregroundStyle(Theme.Palette.brand)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Theme.Palette.surface)
            .clipShape(.capsule)
            .overlay(Capsule().stroke(Theme.Palette.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}
