import SwiftUI
import UIKit
import JiggerCore

/// A finished PDF, ready to preview, share or print.
struct PDFFile {
    let data: Data
    let fileName: String
    let documentName: String
    let pages: Int

    /// Writes the PDF to a temporary file under its own name, for sharing or saving to Files.
    func writeTemporaryFile() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("CostSheets", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent(fileName)
        try data.write(to: url, options: .atomic)
        return url
    }
}

/// Turns a cost sheet into a paginated PDF (US Letter) using the system's HTML print layout.
enum CostSheetPDF {
    static let pageSize = CGSize(width: 612, height: 792)
    static let margins = UIEdgeInsets(top: 48, left: 44, bottom: 48, right: 44)

    static func render(_ sheet: CostSheet) -> Data { file(sheet).data }

    static func file(_ sheet: CostSheet) -> PDFFile { file(sheet, layout(sheet)) }

    /// The document at the largest text size that fits one page. When none does, it runs onto more pages at
    /// `comfortable` instead of shrinking until nobody can read it.
    static func fitting(sizes: [Double] = [11, 10, 9.25, 8.5, 8], comfortable: Double = 9.5,
                        _ make: (Double) -> CostSheet) -> PDFFile {
        for size in sizes {
            let sheet = make(size), renderer = layout(sheet)
            if renderer.numberOfPages <= 1 { return file(sheet, renderer) }
        }
        return file(make(comfortable))
    }

    private static func layout(_ sheet: CostSheet) -> UIPrintPageRenderer {
        let renderer = PageRenderer(page: CGRect(origin: .zero, size: pageSize), margins: margins)
        renderer.addPrintFormatter(UIMarkupTextPrintFormatter(markupText: sheet.html), startingAtPageAt: 0)
        return renderer
    }

    private static func file(_ sheet: CostSheet, _ renderer: UIPrintPageRenderer) -> PDFFile {
        let data = NSMutableData()
        UIGraphicsBeginPDFContextToData(data, renderer.paperRect, [
            kCGPDFContextTitle as String: sheet.documentName,
            kCGPDFContextCreator as String: "Jigger",
        ])
        let pages = max(renderer.numberOfPages, 1)
        renderer.prepare(forDrawingPages: NSRange(location: 0, length: pages))
        for i in 0..<pages {
            UIGraphicsBeginPDFPage()
            renderer.drawPage(at: i, in: UIGraphicsGetPDFContextBounds())
        }
        UIGraphicsEndPDFContext()
        return PDFFile(data: data as Data, fileName: sheet.fileName, documentName: sheet.documentName, pages: pages)
    }

    /// Writes the PDF to a temporary file named after the drink, for sharing or saving to Files.
    static func writeTemporaryFile(_ sheet: CostSheet) throws -> URL { try file(sheet).writeTemporaryFile() }

    private final class PageRenderer: UIPrintPageRenderer {
        private let page: CGRect
        private let printable: CGRect

        init(page: CGRect, margins: UIEdgeInsets) {
            self.page = page
            self.printable = page.inset(by: margins)
            super.init()
        }

        override var paperRect: CGRect { page }
        override var printableRect: CGRect { printable }
    }
}

/// AirPrint for any of the PDFs.
enum CostSheetPrinter {
    /// Shows the print dialog. Returns false when printing isn't available.
    @discardableResult
    static func print(_ file: PDFFile) -> Bool {
        guard UIPrintInteractionController.isPrintingAvailable else { return false }
        let info = UIPrintInfo(dictionary: nil)
        info.outputType = .general
        info.jobName = file.documentName
        let controller = UIPrintInteractionController.shared
        controller.printInfo = info
        controller.printingItem = file.data
        controller.present(animated: true)
        return true
    }
}

/// Print and share actions shared by every screen that offers a PDF.
@MainActor
enum PDFActions {
    static func share(_ sheet: CostSheet, store: AppStore) { share(CostSheetPDF.file(sheet), store: store) }

    static func print(_ sheet: CostSheet, store: AppStore) { print(CostSheetPDF.file(sheet), store: store) }

    static func share(_ file: PDFFile, store: AppStore) {
        do {
            ActivityPresenter.present(try file.writeTemporaryFile())
        } catch {
            store.showToast("Couldn’t create the PDF")
        }
    }

    static func print(_ file: PDFFile, store: AppStore) {
        if !CostSheetPrinter.print(file) { store.showToast("Printing isn’t available here") }
    }
}

/// Toolbar button with Share PDF and Print. The document is built only when chosen.
struct PDFExportMenu: View {
    @Environment(AppStore.self) private var store
    let identifier: String
    var disabled = false
    let makeSheet: () -> CostSheet

    var body: some View {
        Menu {
            Button { PDFActions.share(makeSheet(), store: store) } label: { Label("Share PDF", systemImage: "square.and.arrow.up") }
            Button { PDFActions.print(makeSheet(), store: store) } label: { Label("Print", systemImage: "printer") }
        } label: {
            Image(systemName: "square.and.arrow.up")
        }
        .tint(Theme.text)
        .disabled(disabled)
        .accessibilityLabel("Print or share PDF")
        .accessibilityIdentifier(identifier)
    }
}

/// Presents the system share sheet (Share, Save to Files, Print, AirDrop, Mail…) from the frontmost screen.
/// Presenting through UIKit works the same from toolbars, menus and sheets, and anchors correctly on iPad.
@MainActor
enum ActivityPresenter {
    static func present(_ url: URL) {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first,
              var top = scene.keyWindow?.rootViewController else { return }
        while let presented = top.presentedViewController { top = presented }
        let controller = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        if let popover = controller.popoverPresentationController {
            popover.sourceView = top.view
            popover.sourceRect = CGRect(x: top.view.bounds.midX, y: top.view.bounds.minY + 64, width: 1, height: 1)
            popover.permittedArrowDirections = []
        }
        top.present(controller, animated: true)
    }
}
