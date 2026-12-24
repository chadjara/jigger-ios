import XCTest

/// Captures App Store screenshots. Skipped in normal CI; the Screenshots workflow runs it with
/// TEST_RUNNER_JIGGER_SCREENSHOTS=1 on the 6.9" iPhone, 13" iPad and iPhone Duo simulators and exports the images.
/// TEST_RUNNER_JIGGER_SCREENSHOT_DEVICE names the files' prefix (e.g. "Duo"); otherwise iPhone or iPad.
final class ScreenshotTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["JIGGER_SCREENSHOTS"] == "1",
                          "Runs only in the Screenshots workflow")
        continueAfterFailure = false
    }

    func testAppStoreScreenshots() throws {
        try XCTSkipIf(ProcessInfo.processInfo.environment["JIGGER_REVIEW"] == "1", "Capturing the design review instead")
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        app = XCUIApplication()
        app.launchArguments = ["-uitesting", "-reset", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launchEnvironment["JIGGER_SEED"] = DemoData.backup
        app.launchEnvironment["OS_ACTIVITY_DT_MODE"] = "NO"   // see JiggerUITests.launch
        app.launchEnvironment["OS_ACTIVITY_MODE"] = "disable"
        app.launch()
        XCTAssertTrue(element("recipeName").waitForExistence(timeout: 20))
        // iPad stays portrait: landscape App Store screenshots show up sideways in share cards.

        // Save the Margarita so the "illustrative prices" banner and toast are gone.
        element("saveRecipe").tap()
        waitForToastToClear()

        if isPad {
            snap("\(device)-01-calculator")
            element("servings.25").tap()
            scrollUntilVisible("batch2")   // clear of the bar along the bottom
            snap("\(device)-02-batch")
            openSidebarItem("sidebar.recipes")
            snap("\(device)-03-recipes")
            openSidebarItem("sidebar.ingredients")
            snap("\(device)-04-ingredients")
            openSidebarItem("sidebar.recipes")
            snapExport("\(device)-05-export")
        } else {
            if device == "iPhone" {
                // Four ingredients rather than the Margarita's five, so Add ingredient sits clear of the tab bar.
                openTab("Recipes")
                element("open.Espresso Martini").tap()
                waitForToastToClear()
            }
            snap("\(device)-01-calculator")
            // isHittable already says yes while something sits under the bottom bar, so scroll by position.
            scrollUntilVisible("grossMargin")
            snap("\(device)-02-pricing")
            scrollUntilVisible("servings.25")
            element("servings.25").tap()
            scrollUntilVisible("batch2")
            snap("\(device)-03-batch")
            openTab("Recipes")
            snap("\(device)-04-recipes")
            openTab("Ingredients")
            snap("\(device)-05-ingredients")
            openTab("Recipes")
            snapExport("\(device)-06-export")
        }
    }

    /// The export screen, from Saved Recipes, once it has counted the pages.
    private func snapExport(_ name: String) {
        element("recipesPDF").tap()
        app.buttons["Export cocktails…"].firstMatch.tap()
        let counted = app.staticTexts.matching(identifier: "export.summary")
            .matching(NSPredicate(format: "label CONTAINS 'fits on 1 page'")).firstMatch
        XCTAssertTrue(counted.waitForExistence(timeout: 20), "the page wasn't laid out")
        snap(name)
    }

    /// Every screen in dark, light and at the largest text size, for checking the design by eye.
    /// Runs only with "review" ticked in the Screenshots workflow; these never go to the App Store.
    /// One test per look, so a problem in one doesn't cost the others.
    func testDesignReviewDark() throws { try review("dark", theme: "dark", textSize: "UICTContentSizeCategoryL") }
    func testDesignReviewLight() throws { try review("light", theme: "light", textSize: "UICTContentSizeCategoryL") }
    func testDesignReviewLargestText() throws {
        try review("large", theme: "dark", textSize: "UICTContentSizeCategoryAccessibilityXXXL")
    }

    private func review(_ look: String, theme: String, textSize: String) throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["JIGGER_REVIEW"] == "1", "Design review captures only")
        captureEveryScreen(look: look, theme: theme, textSize: textSize)
    }

    private func captureEveryScreen(look: String, theme: String, textSize: String) {
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        let name = "\(device)-\(look)"
        launch(theme: theme, textSize: textSize, seed: nil)
        snap("\(name)-01-first-launch")
        launch(theme: theme, textSize: textSize, seed: DemoData.backup)
        element("saveRecipe").tap()
        waitForToastToClear()
        snap("\(name)-02-mix")
        if isPad {
            XCUIDevice.shared.orientation = .landscapeLeft
            sleep(2)
            snap("\(name)-03-mix-landscape")
            XCUIDevice.shared.orientation = .portrait
            sleep(2)
        }
        if !isPad || look == "large" {
            for page in 1...(look == "large" ? 7 : 3) {
                dragUp(from: 0.8, to: 0.2)
                snap("\(name)-03-mix-page\(page)")
            }
        }
        launch(theme: theme, textSize: textSize, seed: DemoData.backup)
        if element("additionalCosts").isHittable == false { scrollUntilVisible("additionalCosts") }
        element("additionalCosts").tap()
        dragUp(from: 0.7, to: 0.3)
        snap("\(name)-04-extras")
        launch(theme: theme, textSize: textSize, seed: DemoData.backup)
        scrollUntilVisible("row0.name")
        element("row0.name").tap()
        snap("\(name)-05-editor")
        dragUp(from: 0.7, to: 0.3)
        snap("\(name)-06-editor-scrolled")
        element("editor.done").tap()
        sleep(1)
        scrollUntilVisible("addFromLibrary")
        element("addFromLibrary").tap()
        snap("\(name)-07-picker")
        launch(theme: theme, textSize: textSize, seed: DemoData.backup)
        open("Recipes", sidebarID: "sidebar.recipes")
        snap("\(name)-08-recipes")
        element("recipesPDF").tap()
        snap("\(name)-08b-export-menu")
        app.buttons["Export cocktails…"].firstMatch.tap()
        sleep(3) // the page is laid out once the choices settle
        snap("\(name)-08c-export")
        dragUp(from: 0.6, to: 0.3)
        snap("\(name)-08d-export-scrolled")
        element("export.preview").tap()
        sleep(2)
        snap("\(name)-08e-export-preview")
        launch(theme: theme, textSize: textSize, seed: DemoData.backup)
        open("Ingredients", sidebarID: "sidebar.ingredients")
        snap("\(name)-09-ingredients")
        element("lib.Campari").tap()
        snap("\(name)-10-ingredient-editor")
        launch(theme: theme, textSize: textSize, seed: DemoData.backup)
        open("Settings", sidebarID: "sidebar.settings")
        snap("\(name)-11-settings")
        launch(theme: theme, textSize: textSize, seed: nil)
        open("Recipes", sidebarID: "sidebar.recipes")
        snap("\(name)-12-recipes-empty")
    }

    private var device: String {
        ProcessInfo.processInfo.environment["JIGGER_SCREENSHOT_DEVICE"].flatMap { $0.isEmpty ? nil : $0 }
            ?? (UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone")
    }

    private func launch(theme: String, textSize: String, seed: String?) {
        app = XCUIApplication()
        app.launchArguments = ["-uitesting", "-reset", "-AppleLanguages", "(en)", "-AppleLocale", "en_US",
                               "-UIPreferredContentSizeCategoryName", textSize]
        app.launchEnvironment["JIGGER_THEME"] = theme
        if let seed { app.launchEnvironment["JIGGER_SEED"] = seed }
        app.launchEnvironment["OS_ACTIVITY_DT_MODE"] = "NO"   // see JiggerUITests.launch
        app.launchEnvironment["OS_ACTIVITY_MODE"] = "disable"
        app.launch()
        _ = element("recipeName")
    }

    private func open(_ tab: String, sidebarID: String) {
        if UIDevice.current.userInterfaceIdiom == .pad { openSidebarItem(sidebarID) } else { openTab(tab) }
    }

    /// Scrolls until the element sits in the middle of the screen, clear of the bars at either end.
    private func scrollUntilVisible(_ id: String) {
        let e = element(id)
        let window = app.windows.firstMatch.frame
        var tries = 0
        while e.exists && e.frame.maxY > window.height * 0.78 && tries < 12 {
            dragUp()
            tries += 1
        }
    }

    private func element(_ id: String) -> XCUIElement {
        let e = app.descendants(matching: .any)[id].firstMatch
        XCTAssertTrue(e.waitForExistence(timeout: 10), "\(id) not found")
        return e
    }

    /// Scrolls the screen's content up by about a third of the window, slowly so it stops where it lands.
    private func dragUp(from: CGFloat = 0.62, to: CGFloat = 0.30) {
        // Along the left margin, so the drag never starts on a stepper, chip or button.
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: UIDevice.current.userInterfaceIdiom == .pad ? 0.5 : 0.02, dy: from))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: UIDevice.current.userInterfaceIdiom == .pad ? 0.5 : 0.02, dy: to))
        start.press(forDuration: 0.1, thenDragTo: end)
        sleep(1)
    }

    /// Taps a tab: the bottom tab bar on iPhone, or Apple's floating tab bar at the top on iPhone Duo
    /// (its tabs are plain buttons).
    private func openTab(_ title: String) {
        let bottom = app.tabBars.buttons[title].firstMatch
        if bottom.waitForExistence(timeout: 3) { return bottom.tap() }
        let floating = app.buttons[title].firstMatch
        XCTAssertTrue(floating.waitForExistence(timeout: 10), "\(title) tab not found")
        floating.tap()
    }

    /// Taps a sidebar entry, revealing the sidebar first if it is collapsed.
    private func openSidebarItem(_ id: String) {
        let item = element(id)
        if !item.isHittable {
            let toggle = app.buttons["ToggleSidebar"].exists ? app.buttons["ToggleSidebar"] : app.buttons["Show Sidebar"]
            if toggle.exists { toggle.tap() }
            _ = item.waitForExistence(timeout: 5)
        }
        item.tap()
    }

    /// Waits for the "Saved" message to go, without failing the capture if it lingers on a slow simulator.
    /// It isn't tapped: if it left at that moment, the tap would land on whatever is underneath.
    private func waitForToastToClear() {
        let toast = app.descendants(matching: .any)["toast"].firstMatch
        _ = toast.waitForExistence(timeout: 2)
        _ = toast.waitForNonExistence(timeout: 15)
    }

    private func snap(_ name: String) {
        sleep(1) // let scrolling and layout settle
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

/// Demo recipes and ingredients for screenshots, in the app's backup format. Prices are illustrative.
enum DemoData {
    static let backup = #"""
    {"app":"jigger","version":1,
     "library":[
      {"id":"lib-gin","name":"London dry gin","price":"28.00","size":"750","sizeUnit":"ml","createdAt":"2026-11-10T18:00:00.000Z","updatedAt":"2026-11-10T18:00:00.000Z"},
      {"id":"lib-campari","name":"Campari","price":"29.99","size":"750","sizeUnit":"ml","createdAt":"2026-11-10T18:00:00.000Z","updatedAt":"2026-11-10T18:00:00.000Z"},
      {"id":"lib-vermouth","name":"Sweet vermouth","price":"16.00","size":"750","sizeUnit":"ml","createdAt":"2026-11-10T18:00:00.000Z","updatedAt":"2026-11-10T18:00:00.000Z"},
      {"id":"lib-bourbon","name":"Bourbon","price":"34.00","size":"750","sizeUnit":"ml","createdAt":"2026-11-10T18:00:00.000Z","updatedAt":"2026-11-10T18:00:00.000Z"},
      {"id":"lib-vodka","name":"Vodka","price":"24.99","size":"1","sizeUnit":"l","createdAt":"2026-11-10T18:00:00.000Z","updatedAt":"2026-11-10T18:00:00.000Z"},
      {"id":"lib-coffee","name":"Coffee liqueur","price":"22.00","size":"750","sizeUnit":"ml","createdAt":"2026-11-10T18:00:00.000Z","updatedAt":"2026-11-10T18:00:00.000Z"},
      {"id":"lib-orange","name":"Orange","price":"0.60","size":"1","sizeUnit":"each","createdAt":"2026-11-10T18:00:00.000Z","updatedAt":"2026-11-10T18:00:00.000Z"}
     ],
     "recipes":[
      {"id":"demo-negroni","name":"Negroni","menuPrice":"13","targetPct":"20","servings":"1","createdAt":"2026-11-12T19:00:00.000Z","updatedAt":"2026-11-18T19:00:00.000Z",
       "lines":[
        {"id":"n1","libId":"lib-gin","amount":"1","amountUnit":"floz"},
        {"id":"n2","libId":"lib-campari","amount":"1","amountUnit":"floz"},
        {"id":"n3","libId":"lib-vermouth","amount":"1","amountUnit":"floz"},
        {"id":"n4","libId":"lib-orange","amount":"0.25","amountUnit":"each"}]},
      {"id":"demo-oldfashioned","name":"Old Fashioned","menuPrice":"14","targetPct":"20","servings":"1","createdAt":"2026-11-12T19:00:00.000Z","updatedAt":"2026-11-17T19:00:00.000Z",
       "lines":[
        {"id":"o1","libId":"lib-bourbon","amount":"2","amountUnit":"floz"},
        {"id":"o2","name":"Demerara syrup","price":"6.00","size":"500","sizeUnit":"ml","amount":"0.25","amountUnit":"floz"},
        {"id":"o3","name":"Angostura bitters","price":"11.99","size":"200","sizeUnit":"ml","amount":"2","amountUnit":"ml"},
        {"id":"o4","libId":"lib-orange","amount":"0.25","amountUnit":"each"}]},
      {"id":"demo-espresso","name":"Espresso Martini","menuPrice":"15","targetPct":"20","servings":"1","createdAt":"2026-11-12T19:00:00.000Z","updatedAt":"2026-11-16T19:00:00.000Z",
       "lines":[
        {"id":"e1","libId":"lib-vodka","amount":"2","amountUnit":"floz"},
        {"id":"e2","libId":"lib-coffee","amount":"1","amountUnit":"floz"},
        {"id":"e3","name":"Espresso shot","price":"0.40","size":"1","sizeUnit":"each","pkgMode":"custom","amount":"1","amountUnit":"each"},
        {"id":"e4","name":"Simple syrup","price":"4.00","size":"1","sizeUnit":"l","amount":"0.25","amountUnit":"floz"}]}
     ]}
    """#
}
