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
        let updatedBalance = NSPredicate(format: "label CONTAINS %@", "28,525.00")
        let expectation = XCTNSPredicateExpectation(predicate: updatedBalance, object: balanceCard)
        XCTAssertEqual(
            XCTWaiter().wait(for: [expectation], timeout: 10),
            .completed,
            "Saving a ¥35 expense should lower total assets from ¥28,560.00 to ¥28,525.00. Balance label: \(balanceCard.label)"
        )
    }

    func testNativeTabBarSwitchesTabsAndKeepsAddButtonAvailable() throws {
        let app = XCUIApplication()
        app.launch()

        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 15), "The bottom navigation should be a native UITabBar")
        XCTAssertTrue(tabBar.buttons["tab.home"].waitForExistence(timeout: 5))
        XCTAssertTrue(tabBar.buttons["tab.transactions"].exists)
        XCTAssertTrue(tabBar.buttons["tab.statistics"].exists)
        XCTAssertTrue(tabBar.buttons["tab.profile"].exists)
        XCTAssertTrue(app.buttons["addButton"].exists, "The add button must stay independent of the four UITabBar items")

        tabBar.buttons["tab.transactions"].tap()
        XCTAssertTrue(
            app.staticTexts["完整账单列表、日历记账、筛选与编辑将在第二阶段接入。现在可以在首页查看最近交易并记录新账单。"]
                .waitForExistence(timeout: 8)
        )
        XCTAssertTrue(app.buttons["addButton"].exists)

        tabBar.buttons["tab.statistics"].tap()
        XCTAssertTrue(
            app.staticTexts["分类占比、趋势对比和月度报告将在第三阶段接入真实账单数据。"]
                .waitForExistence(timeout: 8)
        )

        tabBar.buttons["tab.profile"].tap()
        XCTAssertTrue(
            app.staticTexts["账户、分类、预算与数据管理将在后续阶段逐步开放。当前所有数据仅保存在本机。"]
                .waitForExistence(timeout: 8)
        )

        tabBar.buttons["tab.home"].tap()
        XCTAssertTrue(app.buttons["home.balanceCard"].waitForExistence(timeout: 8))

        app.buttons["addButton"].tap()
        XCTAssertTrue(app.textFields["amountField"].waitForExistence(timeout: 8), "The independent plus button should open the add-entry sheet")
    }
}
