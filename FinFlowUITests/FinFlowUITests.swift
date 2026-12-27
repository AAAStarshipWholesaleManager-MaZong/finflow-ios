import XCTest

@MainActor
final class FinFlowUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Debug-only gate bypass: UI tests exercise the unlocked app and keep
    /// deterministic Simplified Chinese labels regardless of simulator locale.
    private func makeApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["FINFLOW_DEBUG_SKIP_LOGIN"] = "1"
        app.launchEnvironment["FINFLOW_UI_TEST"] = "1"
        app.launchArguments += ["-finflow.interfaceLanguage", "zh-Hans"]
        return app
    }

    func testAddExpenseFromCentreButtonUpdatesHomeBalance() throws {
        let app = makeApp()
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

        let balanceCard = app.descendants(matching: .any)["home.balanceCard"]
        XCTAssertTrue(balanceCard.waitForExistence(timeout: 10), "Home should be visible after saving")
        let updatedBalance = NSPredicate(format: "label CONTAINS %@", "31,725.00")
        let expectation = XCTNSPredicateExpectation(predicate: updatedBalance, object: balanceCard)
        XCTAssertEqual(
            XCTWaiter().wait(for: [expectation], timeout: 10),
            .completed,
            "Saving a ¥35 expense should lower total assets from ¥31,760.00 to ¥31,725.00. Balance label: \(balanceCard.label)"
        )
    }

    func testSignedInQuickActionsOpenEntrySheetInsteadOfLogin() throws {
        let app = makeApp()
        app.launch()

        let expenseAction = app.buttons["记支出"]
        XCTAssertTrue(expenseAction.waitForExistence(timeout: 15), "Home quick actions should be visible")
        expenseAction.tap()
        XCTAssertTrue(
            app.textFields["amountField"].waitForExistence(timeout: 8),
            "记支出 must open the entry sheet for a signed-in account, not the login screen"
        )
        XCTAssertFalse(app.staticTexts["auth.loginTitle"].exists, "A signed-in quick action must not jump to login")
    }

    func testNativeTabBarSwitchesTabsAndKeepsAddButtonAvailable() throws {
        let app = makeApp()
        app.launch()

        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 15), "The bottom navigation should be a native UITabBar")
        XCTAssertTrue(tabBar.buttons["tab.home"].waitForExistence(timeout: 5))
        XCTAssertTrue(tabBar.buttons["tab.transactions"].exists)
        XCTAssertTrue(tabBar.buttons["tab.statistics"].exists)
        XCTAssertTrue(tabBar.buttons["tab.profile"].exists)
        XCTAssertTrue(app.buttons["addButton"].exists, "The add button must stay independent of the four UITabBar items")

        tabBar.buttons["tab.transactions"].tap()
        XCTAssertTrue(app.textFields["transactions.search"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["transactions.mode.calendar"].exists)
        XCTAssertTrue(app.buttons["transactions.categories"].exists)
        XCTAssertTrue(app.buttons["addButton"].exists)

        tabBar.buttons["tab.statistics"].tap()
        XCTAssertTrue(app.buttons["statistics.openReport"].waitForExistence(timeout: 5))

        tabBar.buttons["tab.profile"].tap()
        XCTAssertTrue(app.buttons["profile.accounts"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["profile.planning"].exists)
        XCTAssertTrue(app.buttons["profile.categories"].exists)
        XCTAssertTrue(app.buttons["profile.edit"].exists)
        XCTAssertTrue(app.buttons["profile.language"].exists)
        XCTAssertTrue(app.buttons["profile.currency"].exists)
        XCTAssertTrue(app.buttons["profile.security"].exists)
        XCTAssertTrue(app.buttons["profile.about"].exists)
        XCTAssertFalse(app.staticTexts["本机数据"].exists, "Developer-style local data must stay out of the Profile page")

        tabBar.buttons["tab.home"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["home.balanceCard"].waitForExistence(timeout: 8))

        app.buttons["addButton"].tap()
        XCTAssertTrue(app.textFields["amountField"].waitForExistence(timeout: 8), "The independent plus button should open the add-entry sheet")
    }

    func testDegradedEverydaySpendingModeHidesAssetsAndTransfer() throws {
        let app = makeApp()
        // Debug-only presentation hook: no Account records are presented to Home.
        app.launchEnvironment["FINFLOW_DEBUG_NO_ASSETS"] = "1"
        app.launch()

        XCTAssertTrue(app.staticTexts["本月花销"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts["本月日常花销概览"].exists)
        XCTAssertFalse(app.staticTexts["TOTAL BALANCE"].exists)
        XCTAssertFalse(app.staticTexts["本月概览"].exists, "The separate monthly card is replaced by the degraded hero")
        XCTAssertFalse(app.buttons["转账"].exists, "Transfers require accounts and are hidden in everyday-spending mode")

        XCTAssertTrue(app.buttons["记支出"].exists)
        XCTAssertTrue(app.buttons["记收入"].exists)
        XCTAssertTrue(app.buttons["钱包"].exists)
        XCTAssertTrue(app.staticTexts["收入"].firstMatch.exists)
        XCTAssertTrue(app.staticTexts["支出"].firstMatch.exists)
        XCTAssertTrue(app.staticTexts["净结余"].firstMatch.exists)
        XCTAssertTrue(app.staticTexts["储蓄率"].firstMatch.exists)
    }

    func testSavingsGoalCanBeAddedFromProfile() throws {
        let app = makeApp()
        app.launch()

        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 15))

        tabBar.buttons["tab.profile"].tap()

        let planningButton = app.buttons["profile.planning"]
        XCTAssertTrue(planningButton.waitForExistence(timeout: 8), "Planning should open from the profile hub")
        planningButton.tap()
        let goalsButton = app.buttons["planning.goals"]
        XCTAssertTrue(goalsButton.waitForExistence(timeout: 8), "Savings goals should open from the planning hub")
        goalsButton.tap()
        XCTAssertTrue(app.staticTexts["储蓄目标"].waitForExistence(timeout: 8))

        let addButton = app.buttons["goals.add"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 5))
        addButton.tap()

        let nameField = app.textFields["goal.name"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 8))
        nameField.tap()
        nameField.typeText("TestGoal")

        let targetField = app.textFields["goal.target"]
        XCTAssertTrue(targetField.waitForExistence(timeout: 5))
        targetField.tap()
        targetField.typeText("1000")

        let savedField = app.textFields["goal.saved"]
        XCTAssertTrue(savedField.waitForExistence(timeout: 5))
        savedField.tap()
        savedField.typeText("200")

        let saveButton = app.buttons["goal.save"]
        XCTAssertTrue(saveButton.waitForExistence(timeout: 5))
        XCTAssertTrue(saveButton.isEnabled, "A name and a positive target amount should enable saving")
        saveButton.tap()

        XCTAssertTrue(app.staticTexts["TestGoal"].waitForExistence(timeout: 8), "The new goal should appear in the local goals list")
        app.buttons["goals.done"].tap()
        app.buttons["planning.done"].tap()
    }

    func testWalletShowsAccountCardsAndOpensBalanceDetail() throws {
        let app = makeApp()
        app.launch()

        let walletAction = app.buttons["钱包"]
        XCTAssertTrue(walletAction.waitForExistence(timeout: 15), "Home should offer the Wallet quick action")
        walletAction.tap()

        XCTAssertTrue(app.buttons["wallet.add"].waitForExistence(timeout: 8), "Wallet should show its own add-account action")
        XCTAssertTrue(app.staticTexts["银行卡"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["招行信用卡"].waitForExistence(timeout: 5), "A credit-card card should show its own liability balance")

        let accountCard = app.descendants(matching: .any)["wallet.card.招行储蓄卡"]
        XCTAssertTrue(accountCard.waitForExistence(timeout: 5))
        accountCard.tap()

        XCTAssertTrue(app.staticTexts["累计流水"].waitForExistence(timeout: 8), "Tapping a Wallet card should open account detail")
        XCTAssertTrue(app.staticTexts["余额变化"].exists)
        XCTAssertTrue(app.buttons["accountDetail.connection"].exists)
        XCTAssertTrue(app.buttons["accountDetail.menu"].exists)
    }

    func testReceiptScannerOpensFromDeepLinkEntryAndAllowsManualFallback() throws {
        let app = makeApp()
        // DEBUG-only hook that presents the same screen as finflow://scan.
        app.launchEnvironment["FINFLOW_DEBUG_OPEN_SCAN"] = "1"
        app.launch()

        XCTAssertTrue(
            app.staticTexts["receiptScanner.title"].waitForExistence(timeout: 12),
            "The receipt scanner should be reachable from the Back Tap / URL route"
        )
        XCTAssertTrue(app.buttons["receiptScanner.choosePhoto"].exists)
        XCTAssertTrue(app.buttons["手动记账"].exists)

        app.buttons["手动记账"].tap()
        XCTAssertTrue(app.textFields["amountField"].waitForExistence(timeout: 8))
    }

    func testTransactionsSearchCalendarStatisticsReportAndBudgetHub() throws {
        let app = makeApp()
        app.launch()

        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 15))

        // Home interaction: the budget capsule morphs into an expanded panel and
        // can open budget management.
        let budgetCapsule = app.buttons["home.budgetCapsule.toggle"]
        XCTAssertTrue(budgetCapsule.waitForExistence(timeout: 10))
        budgetCapsule.tap()
        let manageBudget = app.buttons["home.budgetCapsule.manage"]
        XCTAssertTrue(manageBudget.waitForExistence(timeout: 5), "Tapping the capsule should expand the budget panel")
        manageBudget.tap()
        XCTAssertTrue(app.staticTexts["预算管理"].waitForExistence(timeout: 8))
        app.buttons["budgets.done"].tap()

        // Phase 2: calendar mode, list mode, search and kind filtering.
        tabBar.buttons["tab.transactions"].tap()

        XCTAssertTrue(app.buttons["transactions.mode.calendar"].waitForExistence(timeout: 5))
        app.buttons["transactions.mode.calendar"].tap()
        XCTAssertTrue(app.staticTexts["transactions.monthTitle"].waitForExistence(timeout: 5))
        app.buttons["transactions.mode.list"].tap()

        let searchField = app.textFields["transactions.search"]
        XCTAssertTrue(searchField.waitForExistence(timeout: 5))
        searchField.tap()
        searchField.typeText("房租\n")
        let rentRow = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "房租")).firstMatch
        XCTAssertTrue(rentRow.waitForExistence(timeout: 8), "Searching 房租 should surface the matching ledger row")
        rentRow.tap()
        XCTAssertTrue(app.staticTexts["账单详情"].waitForExistence(timeout: 8), "Tapping a ledger row should push the detail view")
        XCTAssertTrue(app.buttons["entryDetail.edit"].exists, "The detail view should offer editing")
        XCTAssertTrue(
            app.navigationBars.buttons.element(boundBy: 0).waitForExistence(timeout: 5),
            "Pushed detail uses the system back button"
        )
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(searchField.waitForExistence(timeout: 8))

        if app.buttons["清除搜索"].exists {
            app.buttons["清除搜索"].tap()
        }
        app.buttons["transactions.kind.income"].tap()
        let salaryRow = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "工资到账")).firstMatch
        XCTAssertTrue(salaryRow.waitForExistence(timeout: 8), "Income filter should surface salary entries")
        app.buttons["transactions.resetFilters"].tap()

        // Phase 3: statistics hub and monthly report sheet.
        tabBar.buttons["tab.statistics"].tap()
        XCTAssertTrue(app.buttons["statistics.openReport"].waitForExistence(timeout: 5))
        app.buttons["statistics.openReport"].tap()
        XCTAssertTrue(app.staticTexts["月度报告"].waitForExistence(timeout: 8), "The monthly report sheet should present")
        app.buttons["关闭月度报告"].tap()

        // Phase 3: profile hub opens the planning sheet and budget management.
        tabBar.buttons["tab.profile"].tap()
        XCTAssertTrue(app.buttons["profile.planning"].waitForExistence(timeout: 5))
        app.buttons["profile.planning"].tap()
        XCTAssertTrue(app.buttons["planning.budgets"].waitForExistence(timeout: 8))
        app.buttons["planning.budgets"].tap()
        XCTAssertTrue(app.staticTexts["预算管理"].waitForExistence(timeout: 8), "Budget management should open from the profile hub")
        XCTAssertTrue(app.staticTexts["总预算"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["budgets.add"].exists)
        app.buttons["budgets.done"].tap()
        app.buttons["planning.done"].tap()

        // Accounts and category management are reachable from the same hub.
        XCTAssertTrue(app.buttons["profile.accounts"].waitForExistence(timeout: 5))
        app.buttons["profile.accounts"].tap()
        XCTAssertTrue(app.buttons["wallet.add"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["总资产"].firstMatch.exists)
        app.buttons["wallet.done"].tap()
    }

    func testLoggedOutAuthLandingAndGuestModeHidePersonalData() throws {
        let app = XCUIApplication()
        app.launchEnvironment["FINFLOW_UI_TEST"] = "1"
        app.launchArguments += ["-finflow.interfaceLanguage", "zh-Hans"]
        app.launch()

        XCTAssertTrue(
            app.staticTexts["auth.loginTitle"].waitForExistence(timeout: 20),
            "A cold launch without a session must show the email login screen"
        )
        XCTAssertTrue(app.textFields["auth.email"].exists)
        XCTAssertTrue(app.buttons["auth.continue"].exists)
        XCTAssertTrue(app.buttons["auth.goRegister"].exists)

        app.buttons["auth.goRegister"].tap()
        XCTAssertTrue(app.staticTexts["auth.registerTitle"].waitForExistence(timeout: 5))
        XCTAssertFalse(
            app.textFields["auth.nickname"].exists,
            "Nickname is collected only after the email code is verified"
        )
        XCTAssertTrue(app.buttons["auth.terms"].exists)
        XCTAssertTrue(app.buttons["auth.privacy"].exists)
        XCTAssertFalse(app.buttons["auth.register"].isEnabled, "Registration requires both agreements")

        app.buttons["auth.goLogin"].tap()
        XCTAssertTrue(app.staticTexts["auth.loginTitle"].waitForExistence(timeout: 5))
        app.buttons["auth.guest"].tap()
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 8), "Guest mode keeps the normal navigation")
        XCTAssertTrue(
            app.descendants(matching: .any)["home.spendingOverview"].waitForExistence(timeout: 8),
            "Guest Home shows the real layout with an empty spending card"
        )
        XCTAssertFalse(app.descendants(matching: .any)["home.balanceCard"].exists, "Guest Home must not expose personal assets")
        XCTAssertTrue(app.buttons["记支出"].exists, "Guest Home keeps its base action boxes")

        tabBar.buttons["tab.transactions"].tap()
        XCTAssertTrue(app.textFields["transactions.search"].waitForExistence(timeout: 5), "Guest sees the Transactions layout")
        XCTAssertTrue(app.staticTexts["这个月还没有账单"].waitForExistence(timeout: 5))

        tabBar.buttons["tab.statistics"].tap()
        XCTAssertTrue(app.staticTexts["statistics.monthTitle"].waitForExistence(timeout: 5), "Guest sees the Statistics layout")

        tabBar.buttons["tab.profile"].tap()
        XCTAssertTrue(app.buttons["guestProfile.login"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["guestProfile.register"].exists)
        XCTAssertTrue(app.buttons["guestProfile.accounts"].exists, "Guest Profile keeps its financial sections")
        XCTAssertFalse(app.buttons["profile.accounts"].exists)
    }
}
