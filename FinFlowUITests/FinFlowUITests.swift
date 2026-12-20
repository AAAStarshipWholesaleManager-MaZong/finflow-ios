import XCTest

@MainActor
final class FinFlowUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testAddExpenseFromCentreButtonUpdatesHomeBalance() throws {
        let app = XCUIApplication()
        app.launch()

        let addButton = app.buttons["addButton"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 15), "The floating add button should be reachable")
        addButton.tap()

        let amountField = app.textFields["amountField"]
        XCTAssertTrue(amountField.waitForExistence(timeout: 8), "The add-entry sheet should be presented")
        amountField.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), "The decimal keyboard should appear")
        amountField.typeText("35")

        let saveButton = app.buttons["saveButton"]
        XCTAssertTrue(saveButton.waitForExistence(timeout: 5), "The save button should exist")
        XCTAssertTrue(saveButton.isEnabled, "The default category and account should make the form valid after entering an amount")
        saveButton.tap()

        let balanceCard = app.buttons["home.balanceCard"]
        XCTAssertTrue(balanceCard.waitForExistence(timeout: 10), "Home should be visible after saving")
        let updatedBalance = NSPredicate(format: "label CONTAINS %@", "28,595.00")
        let expectation = XCTNSPredicateExpectation(predicate: updatedBalance, object: balanceCard)
        XCTAssertEqual(
            XCTWaiter().wait(for: [expectation], timeout: 10),
            .completed,
            "Saving a ¥35 expense should raise total assets from ¥28,560.00 to ¥28,595.00. Balance label: \(balanceCard.label)"
        )
    }
}
