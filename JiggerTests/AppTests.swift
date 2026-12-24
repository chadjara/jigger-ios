import XCTest
import PDFKit
import JiggerCore
@testable import Jigger

/// App-target tests: things that need UIKit (PDF rendering, colours). Formula and state tests live in JiggerKit.
final class AppTests: XCTestCase {
    private func store() -> AppStore {
        AppStore(storage: MemoryStore(), locale: Locale(identifier: "en_US"), autosaveDelay: nil)
    }

    @MainActor
    func testCostSheetRendersAsAPaginatedPDF() throws {
        let s = store()
        s.setRecipe(.servings, "25")
        let data = CostSheetPDF.render(s.costSheet(for: s.draft))
        XCTAssertEqual(String(decoding: data.prefix(4), as: UTF8.self), "%PDF")
        let doc = try XCTUnwrap(PDFDocument(data: data))
        XCTAssertGreaterThanOrEqual(doc.pageCount, 1)
        let text = (0..<doc.pageCount).compactMap { doc.page(at: $0)?.string }.joined(separator: "\n")
        // Section headings are set in capitals by the sheet's CSS, so match case-insensitively.
        for expected in ["Classic Margarita", "$3.69", "Price ladder", "overhead"] {
            XCTAssertTrue(text.localizedCaseInsensitiveContains(expected), "PDF text is missing \(expected)")
        }
    }

    @MainActor
    func testLongRecipesFlowOntoMorePages() throws {
        let s = store()
        for _ in 0..<24 { s.addLine() }
        for line in s.draft.lines { s.setLine(line.id, .name, "Ingredient with a fairly long descriptive name"); s.setLine(line.id, .wastePct, "5") }
        let doc = try XCTUnwrap(PDFDocument(data: CostSheetPDF.render(s.costSheet(for: s.draft))))
        XCTAssertGreaterThan(doc.pageCount, 1)
    }

    @MainActor
    func testCostSheetFileIsWrittenWithTheDrinkName() throws {
        let s = store()
        let url = try CostSheetPDF.writeTemporaryFile(s.costSheet(for: s.draft))
        XCTAssertEqual(url.lastPathComponent, "classic-margarita-cost-sheet.pdf")
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
    }

    @MainActor
    func testRecipeBookAndPriceListRenderAsSearchablePDFs() throws {
        let s = store()
        s.saveRecipe()
        s.addLibraryItem(name: "Tito’s Vodka", price: "24.99", size: "750", sizeUnit: .ml)
        let book = try XCTUnwrap(PDFDocument(data: CostSheetPDF.render(s.recipeBook())))
        let bookText = (0..<book.pageCount).compactMap { book.page(at: $0)?.string }.joined(separator: "\n")
        for expected in ["Recipe book", "Classic Margarita", "Blanco tequila", "$3.69"] {
            XCTAssertTrue(bookText.localizedCaseInsensitiveContains(expected), "recipe book PDF is missing \(expected)")
        }
        let list = try XCTUnwrap(PDFDocument(data: CostSheetPDF.render(s.ingredientPriceList())))
        let listText = (0..<list.pageCount).compactMap { list.page(at: $0)?.string }.joined(separator: "\n")
        for expected in ["Bar price list", "Tito’s Vodka", "$0.99 / oz"] {
            XCTAssertTrue(listText.localizedCaseInsensitiveContains(expected), "price list PDF is missing \(expected)")
        }
    }

    /// `count` cocktails of four ingredients each; every name and last ingredient is one of a kind.
    @MainActor
    private func bar(of count: Int) throws -> AppStore {
        let recipes = (1...count).map { n -> [String: Any] in
            let id = String(format: "%02d", n)
            let lines = [("2", "Single barrel bourbon"), ("0.75", "Fresh lemon juice"), ("0.5", "Demerara syrup"), ("0.25", "Finish\(id)")]
            return ["id": "r\(id)", "name": "House\(id) Sour", "menuPrice": "14", "targetPct": "20", "servings": "1",
                    "createdAt": "2026-11-12T19:00:00.000Z", "updatedAt": "2026-11-12T19:00:00.000Z",
                    "lines": lines.enumerated().map { i, l in
                        ["id": "l\(id)\(i)", "name": l.1, "price": "30", "size": "750", "sizeUnit": "ml", "amount": l.0, "amountUnit": "floz"]
                    }]
        }
        let s = store()
        let backup: [String: Any] = ["app": "jigger", "version": 1, "library": [Any](), "recipes": recipes]
        s.importBackup(try JSONSerialization.data(withJSONObject: backup))
        XCTAssertEqual(s.recipes.count, count)
        return s
    }

    @MainActor
    private func page(_ s: AppStore, _ options: CocktailPageOptions = .init()) -> PDFFile {
        CostSheetPDF.fitting { s.cocktailPage(Set(s.recipes.map(\.id)), options: options, textSize: $0) }
    }

    /// Keeps a picture of every page with the test results, to check the layout by eye.
    private func attach(_ doc: PDFDocument, _ name: String) {
        for i in 0..<doc.pageCount {
            guard let page = doc.page(at: i) else { continue }
            let picture = XCTAttachment(image: page.thumbnail(of: CGSize(width: 1224, height: 1584), for: .mediaBox))
            picture.name = "PDF-\(name)-page\(i + 1)"
            picture.lifetime = .keepAlways
            add(picture)
        }
    }

    @MainActor
    func testAFewCocktailsFitOnOnePage() throws {
        for (count, options, name) in [(2, CocktailPageOptions(), "2-specs"), (8, CocktailPageOptions(), "8-specs"),
                                       (9, CocktailPageOptions(costs: true), "9-costs"),
                                       (24, CocktailPageOptions(ingredients: false, costs: true), "24-table")] {
            let s = try bar(of: count)
            let file = page(s, options)
            let doc = try XCTUnwrap(PDFDocument(data: file.data))
            attach(doc, name)
            XCTAssertEqual(file.pages, 1, "\(name) should fit one page")
            XCTAssertEqual(doc.pageCount, file.pages)
            let text = try XCTUnwrap(doc.page(at: 0)?.string)
            for r in s.recipes { XCTAssertTrue(text.contains(r.name), "\(name) is missing \(r.name)") }
        }
    }

    @MainActor
    func testManyCocktailsRunOntoMorePagesWithoutLosingOrSplittingOne() throws {
        let file = page(try bar(of: 60), CocktailPageOptions(costs: true))
        let doc = try XCTUnwrap(PDFDocument(data: file.data))
        attach(doc, "60-costs")
        XCTAssertGreaterThan(file.pages, 1)
        XCTAssertEqual(doc.pageCount, file.pages)
        let pages = (0..<doc.pageCount).compactMap { doc.page(at: $0)?.string }
        for n in 1...60 {
            let id = String(format: "%02d", n)
            let start = pages.firstIndex { $0.contains("House\(id)") }
            XCTAssertNotNil(start, "cocktail \(id) is missing")
            XCTAssertEqual(start, pages.firstIndex { $0.contains("Finish\(id)") }, "cocktail \(id) is split across pages")
        }
    }

    func testThemeHasDistinctLightAndDarkPalettes() {
        let dark = UIColor(Theme.bg).resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark))
        let light = UIColor(Theme.bg).resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))
        XCTAssertNotEqual(dark, light)
    }

    func testBackupDocumentKeepsItsBytes() throws {
        let s = store()
        let data = try s.exportBackup()
        XCTAssertEqual(BackupDocument(data: data).data, data)
    }
}
