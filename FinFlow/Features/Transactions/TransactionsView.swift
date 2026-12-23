import SwiftData
import SwiftUI

private enum TransactionsMode: String, CaseIterable, Identifiable {
    case list
    case calendar

    var id: String { rawValue }

    var title: String {
        switch self {
        case .list: "列表"
        case .calendar: "日历"
        }
    }

    var symbolName: String {
        switch self {
        case .list: "list.bullet"
        case .calendar: "calendar"
        }
    }
}

private enum EntryKindFilter: String, CaseIterable, Identifiable {
    case all
    case expense
    case income
    case transfer

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: "全部"
        case .expense: "支出"
        case .income: "收入"
        case .transfer: "转账"
        }
    }

    func matches(_ kind: TransactionKind) -> Bool {
        switch self {
        case .all: true
        case .expense: kind == .expense
        case .income: kind == .income
        case .transfer: kind == .transfer
        }
    }
}

private struct LedgerRoute: Hashable {
    let id: UUID
}

/// Phase 2 transactions hub: date-grouped ledger, month calendar with day
/// selection, search, kind/category filters and native zoom transitions into
/// editable entry details.
struct TransactionsView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \Transfer.date, order: .reverse) private var transfers: [Transfer]
    @Query(sort: \Category.sortOrder) private var categories: [Category]

    @State private var mode: TransactionsMode = .list
    @State private var anchorMonth = Date()
    @State private var selectedDay = Date()
    @State private var kindFilter: EntryKindFilter = .all
    @State private var categoryFilterID: UUID?
    @State private var searchText = ""
    @State private var showCategoryManagement = false
    @State private var now = Date()

    @Namespace private var modeNamespace
    @Namespace private var zoomNamespace

    private var calendar: Calendar { .current }

    var body: some View {
        NavigationStack {
            ZStack {
                FinFlowBackground()

                ScrollView {
                    VStack(alignment: .leading, spacing: FinFlowLayout.moduleSpacing) {
                        searchField
                            .ffStaggeredAppear(0)

                        modeAndFilters
                            .ffStaggeredAppear(1)

                        monthNavigator
                            .ffStaggeredAppear(2)

                        summaryStrip
                            .ffStaggeredAppear(3)

                        if mode == .calendar {
                            calendarGrid
                                .padding(FinFlowLayout.groupSpacing)
                                .background(
                                    FinFlowColor.surface,
                                    in: RoundedRectangle(
                                        cornerRadius: FinFlowRadius.container,
                                        style: .continuous
                                    )
                                )
                                .overlay(
                                    RoundedRectangle(
                                        cornerRadius: FinFlowRadius.container,
                                        style: .continuous
                                    )
                                    .strokeBorder(FinFlowColor.hairline.opacity(0.8), lineWidth: 0.8)
                                )
                                .ffStaggeredAppear(4)
                        }

                        entryList
                    }
                    .padding(.horizontal, FinFlowLayout.pageHorizontal)
                    .padding(.top, FinFlowLayout.tightSpacing)
                    .padding(.bottom, FinFlowLayout.moduleSpacing)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
                .ffBottomNavigationClearance()
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                header
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: LedgerRoute.self) { route in
                if let entry = entry(for: route.id) {
                    zoomDestination(EntryDetailSheet(entry: entry), id: route.id)
                } else {
                    ContentUnavailableView("账单不存在", systemImage: "tray")
                }
            }
        }
        .sheet(isPresented: $showCategoryManagement) {
            CategoryManagementView()
        }
        .onAppear {
            now = .now
            selectedDay = defaultSelectedDay(for: anchorMonth)
        }
        .onChange(of: mode) { _, newMode in
            guard newMode == .calendar else { return }
            withAnimation(reduceMotion ? nil : FinFlowMotion.selection) {
                selectedDay = defaultSelectedDay(for: anchorMonth)
            }
        }
        .task {
            #if DEBUG
            if ProcessInfo.processInfo.environment["FINFLOW_DEBUG_TRANSACTIONS_MODE"] == "calendar" {
                mode = .calendar
            }
            #endif
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .center, spacing: FinFlowLayout.groupSpacing) {
            VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
                Text("账单")
                    .font(FinFlowFont.title)
                    .foregroundStyle(FinFlowColor.ink)
                    .accessibilityIdentifier("transactions.title")

                Text("按日期整理每一笔收支")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
            }

            Spacer(minLength: FinFlowLayout.tightSpacing)

            Button {
                FinFlowHaptics.selection()
                showCategoryManagement = true
            } label: {
                Image(systemName: "tag")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(FinFlowColor.ink)
                    .frame(width: 38, height: 38)
                    .ffGlassCircle(interactive: true)
            }
            .buttonStyle(FFPressableStyle(pressedScale: 0.94))
            .accessibilityLabel("分类管理")
            .accessibilityIdentifier("transactions.categories")
        }
        .padding(.horizontal, FinFlowLayout.pageHorizontal)
        .padding(.top, FinFlowLayout.microSpacing)
        .padding(.bottom, FinFlowLayout.tightSpacing)
        .background(FinFlowColor.background.ignoresSafeArea(edges: .top))
    }

    // MARK: Search

    private var searchField: some View {
        HStack(spacing: FinFlowLayout.tightSpacing) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(FinFlowColor.textTertiary)

            TextField("搜索备注、分类、账户或标签", text: $searchText)
                .font(FinFlowFont.body)
                .foregroundStyle(FinFlowColor.ink)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .accessibilityIdentifier("transactions.search")

            if !searchText.isEmpty {
                Button {
                    searchText = ""
                    FinFlowHaptics.selection()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(FinFlowColor.textTertiary)
                        .frame(width: 30, height: 30)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("清除搜索")
            }
        }
        .padding(.horizontal, FinFlowLayout.groupSpacing)
        .frame(height: 46)
        .background(
            FinFlowColor.surface,
            in: RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                .strokeBorder(FinFlowColor.hairline.opacity(0.85), lineWidth: 0.8)
        )
    }

    // MARK: Mode and kind filters

    private var modeAndFilters: some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
            HStack(spacing: FinFlowLayout.groupSpacing) {
                HStack(spacing: 3) {
                    ForEach(TransactionsMode.allCases) { option in
                        let isSelected = mode == option
                        Button {
                            guard mode != option else { return }
                            FinFlowHaptics.selection()
                            withAnimation(reduceMotion ? nil : FinFlowMotion.selection) {
                                mode = option
                            }
                        } label: {
                            HStack(spacing: FinFlowLayout.microSpacing) {
                                Image(systemName: option.symbolName)
                                    .font(.system(size: 11, weight: .semibold))
                                Text(option.title)
                                    .font(FinFlowFont.caption)
                                    .fontWeight(isSelected ? .semibold : .medium)
                            }
                            .foregroundStyle(isSelected ? FinFlowColor.ink : FinFlowColor.textSecondary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 34)
                            .background {
                                if isSelected {
                                    Capsule(style: .continuous)
                                        .fill(FinFlowColor.segmentedThumb)
                                        .overlay(
                                            Capsule(style: .continuous)
                                                .strokeBorder(FinFlowColor.hairline.opacity(0.8), lineWidth: 0.6)
                                        )
                                        .shadow(color: Color.black.opacity(0.06), radius: 5, x: 0, y: 2)
                                        .matchedGeometryEffect(id: "transactions.mode", in: modeNamespace)
                                }
                            }
                            .contentShape(Capsule())
                        }
                        .buttonStyle(FFPressableStyle(pressedScale: 0.97))
                        .accessibilityLabel(option.title)
                        .accessibilityIdentifier("transactions.mode.\(option.rawValue)")
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
                .padding(FinFlowLayout.microSpacing)
                .frame(width: 150)
                .background(Capsule(style: .continuous).fill(FinFlowColor.segmentedTrack))

                Spacer(minLength: 0)

                if hasActiveFilters {
                    Button {
                        resetFilters()
                    } label: {
                        Label("重置", systemImage: "arrow.counterclockwise")
                            .font(FinFlowFont.caption)
                            .foregroundStyle(FinFlowColor.brandInk)
                            .frame(minHeight: 36)
                    }
                    .buttonStyle(FFPressableStyle(pressedScale: 0.95))
                    .accessibilityLabel("重置筛选")
                    .accessibilityIdentifier("transactions.resetFilters")
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: FinFlowLayout.tightSpacing) {
                    ForEach(EntryKindFilter.allCases) { option in
                        filterChip(
                            title: option.title,
                            isSelected: kindFilter == option,
                            identifier: "transactions.kind.\(option.rawValue)"
                        ) {
                            selectKindFilter(option)
                        }
                    }

                    if kindFilter != .transfer {
                        categoryFilterMenu
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private func filterChip(
        title: String,
        isSelected: Bool,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            FinFlowHaptics.selection()
            withAnimation(reduceMotion ? nil : FinFlowMotion.selection) {
                action()
            }
        } label: {
            Text(title)
                .font(FinFlowFont.caption)
                .fontWeight(isSelected ? .semibold : .medium)
                .foregroundStyle(isSelected ? FinFlowColor.brandInk : FinFlowColor.textSecondary)
                .padding(.horizontal, FinFlowLayout.groupSpacing)
                .frame(height: 34)
                .background(
                    Capsule(style: .continuous)
                        .fill(isSelected ? FinFlowColor.brand.opacity(0.13) : FinFlowColor.surface)
                )
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(
                            isSelected ? FinFlowColor.brand.opacity(0.32) : FinFlowColor.hairline.opacity(0.85),
                            lineWidth: 0.8
                        )
                )
        }
        .buttonStyle(FFPressableStyle(pressedScale: 0.95))
        .accessibilityIdentifier(identifier)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var categoryFilterMenu: some View {
        Menu {
            Button {
                categoryFilterID = nil
            } label: {
                Label("全部分类", systemImage: categoryFilterID == nil ? "checkmark" : "circle")
            }

            ForEach(filteredCategoryPool) { category in
                Button {
                    categoryFilterID = category.id
                    FinFlowHaptics.selection()
                } label: {
                    Label(category.name, systemImage: category.icon)
                }
            }
        } label: {
            HStack(spacing: FinFlowLayout.microSpacing) {
                Image(systemName: "circle.grid.2x2")
                    .font(.system(size: 11, weight: .semibold))
                Text(selectedCategoryLabel)
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .bold))
            }
            .font(FinFlowFont.caption)
            .fontWeight(categoryFilterID == nil ? .medium : .semibold)
            .foregroundStyle(categoryFilterID == nil ? FinFlowColor.textSecondary : FinFlowColor.brandInk)
            .padding(.horizontal, FinFlowLayout.groupSpacing)
            .frame(height: 34)
            .background(
                Capsule(style: .continuous)
                    .fill(categoryFilterID == nil ? FinFlowColor.surface : FinFlowColor.brand.opacity(0.13))
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(
                        categoryFilterID == nil ? FinFlowColor.hairline.opacity(0.85) : FinFlowColor.brand.opacity(0.32),
                        lineWidth: 0.8
                    )
            )
        }
        .accessibilityLabel("分类筛选，当前：\(selectedCategoryLabel)")
        .accessibilityIdentifier("transactions.categoryFilter")
    }

    // MARK: Month navigator

    private var monthNavigator: some View {
        HStack(spacing: FinFlowLayout.groupSpacing) {
            monthShiftButton(symbol: "chevron.left", label: "上个月", delta: -1)

            Text(FinFlowFormat.monthYearTitle(anchorMonth, calendar: calendar))
                .font(FinFlowFont.label)
                .foregroundStyle(FinFlowColor.ink)
                .frame(minWidth: 104)
                .accessibilityIdentifier("transactions.monthTitle")

            monthShiftButton(symbol: "chevron.right", label: "下个月", delta: 1)

            Spacer(minLength: FinFlowLayout.tightSpacing)

            if !calendar.isDate(anchorMonth, equalTo: now, toGranularity: .month) {
                Button {
                    jumpToCurrentMonth()
                } label: {
                    Text("回到本月")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.brandInk)
                        .padding(.horizontal, FinFlowLayout.groupSpacing)
                        .frame(height: 32)
                        .background(Capsule().fill(FinFlowColor.brand.opacity(0.10)))
                }
                .buttonStyle(FFPressableStyle(pressedScale: 0.94))
                .accessibilityIdentifier("transactions.currentMonth")
            }
        }
    }

    private func monthShiftButton(symbol: String, label: String, delta: Int) -> some View {
        Button {
            shiftMonth(delta)
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(FinFlowColor.ink)
                .frame(width: 34, height: 34)
                .background(Circle().fill(FinFlowColor.surface))
                .overlay(Circle().strokeBorder(FinFlowColor.hairline.opacity(0.85), lineWidth: 0.8))
        }
        .buttonStyle(FFPressableStyle(pressedScale: 0.90))
        .accessibilityLabel(label)
        .accessibilityIdentifier("transactions.\(delta < 0 ? "previousMonth" : "nextMonth")")
    }

    // MARK: Summary

    private var summaryStrip: some View {
        let totals = visibleTotals
        return HStack(spacing: 0) {
            summaryItem(label: "收入", amount: totals.income, tint: FinFlowColor.income)
            summaryDivider
            summaryItem(label: "支出", amount: totals.expense, tint: FinFlowColor.expense)
            summaryDivider
            summaryItem(label: "结余", amount: totals.net, tint: totals.net >= 0 ? FinFlowColor.ink : FinFlowColor.expense)
        }
        .padding(.vertical, FinFlowLayout.groupSpacing)
        .overlay(alignment: .top) { FinFlowDivider() }
        .overlay(alignment: .bottom) { FinFlowDivider() }
    }

    private func summaryItem(label: String, amount: Decimal, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
            Text(label)
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
            MoneyText(amount: amount, sign: .none, font: FinFlowFont.label, color: tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var summaryDivider: some View {
        Rectangle()
            .fill(FinFlowColor.hairline)
            .frame(width: 1, height: 30)
            .padding(.horizontal, FinFlowLayout.groupSpacing)
    }

    // MARK: Calendar grid

    private var calendarGrid: some View {
        let bounds = monthBounds
        let days = daysInMonth(startingAt: bounds.start)
        let leading = leadingBlankCount(for: bounds.start)
        let markers = dayMarkers

        return VStack(spacing: FinFlowLayout.tightSpacing) {
            HStack(spacing: 0) {
                ForEach(weekdaySymbols.indices, id: \.self) { index in
                    Text(weekdaySymbols[index])
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textTertiary)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.bottom, 2)

            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7),
                spacing: 6
            ) {
                ForEach(0..<leading, id: \.self) { _ in
                    Color.clear.frame(height: 44)
                }

                ForEach(days, id: \.self) { day in
                    calendarDayCell(day: day, marker: markers[calendar.startOfDay(for: day)])
                }
            }
        }
    }

    private func calendarDayCell(day: Date, marker: DayMarker?) -> some View {
        let dayStart = calendar.startOfDay(for: day)
        let isSelected = calendar.isDate(dayStart, inSameDayAs: selectedDay)
        let isToday = calendar.isDate(dayStart, inSameDayAs: now)
        let dayNumber = calendar.component(.day, from: dayStart)
        let hasEntries = marker?.hasExpense == true || marker?.hasIncome == true || marker?.hasTransfer == true

        return Button {
            guard !isSelected else { return }
            FinFlowHaptics.selection()
            withAnimation(reduceMotion ? nil : FinFlowMotion.selection) {
                selectedDay = dayStart
            }
        } label: {
            VStack(spacing: 3) {
                Text("\(dayNumber)")
                    .font(.system(size: 14, weight: isSelected ? .semibold : .medium))
                    .monospacedDigit()
                    .foregroundStyle(
                        isSelected
                            ? FinFlowColor.brandInk
                            : (hasEntries ? FinFlowColor.ink : FinFlowColor.textTertiary)
                    )
                    .frame(width: 30, height: 30)
                    .background {
                        if isSelected {
                            Circle().fill(FinFlowColor.brand.opacity(0.16))
                        } else if isToday {
                            Circle().strokeBorder(FinFlowColor.brand.opacity(0.5), lineWidth: 1)
                        }
                    }

                HStack(spacing: 2) {
                    if marker?.hasExpense == true {
                        Circle().fill(FinFlowColor.expense).frame(width: 4, height: 4)
                    }
                    if marker?.hasIncome == true {
                        Circle().fill(FinFlowColor.income).frame(width: 4, height: 4)
                    }
                    if marker?.hasTransfer == true {
                        Circle().fill(FinFlowColor.transfer).frame(width: 4, height: 4)
                    }
                }
                .frame(height: 4)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(FFPressableStyle(pressedScale: 0.88))
        .accessibilityLabel("\(calendar.component(.month, from: dayStart))月\(dayNumber)日")
        .accessibilityValue(marker?.accessibilityValue ?? "无账单")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: Entry list

    @ViewBuilder
    private var entryList: some View {
        let groups = groupedEntries

        if groups.isEmpty {
            emptyState
        } else {
            LazyVStack(alignment: .leading, spacing: 0) {
                if mode == .calendar {
                    HStack(alignment: .firstTextBaseline) {
                        Text(FinFlowFormat.relativeDay(selectedDay, now: now))
                            .font(FinFlowFont.label)
                            .foregroundStyle(FinFlowColor.ink)
                        Text(FinFlowFormat.weekday(selectedDay))
                            .font(FinFlowFont.caption)
                            .foregroundStyle(FinFlowColor.textTertiary)
                        Spacer()
                        if let marker = dayMarkers[calendar.startOfDay(for: selectedDay)] {
                            Text(marker.summaryLabel)
                                .font(FinFlowFont.caption)
                                .foregroundStyle(FinFlowColor.textSecondary)
                        }
                    }
                    .padding(.bottom, FinFlowLayout.tightSpacing)
                }

                ForEach(groups.indices, id: \.self) { index in
                    dayGroup(groups[index], index: index)
                }
            }
        }
    }

    private func dayGroup(
        _ group: DayGroup,
        index: Int
    ) -> some View {
        let income = group.entries.reduce(Decimal.zero) { partial, entry in
            if case .transaction(let transaction) = entry, transaction.kind == .income {
                return partial + transaction.amount
            }
            return partial
        }
        let expense = group.entries.reduce(Decimal.zero) { partial, entry in
            if case .transaction(let transaction) = entry, transaction.kind == .expense {
                return partial + transaction.amount
            }
            return partial
        }

        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: FinFlowLayout.tightSpacing) {
                Text(FinFlowFormat.relativeDay(group.day, now: now))
                    .font(FinFlowFont.label)
                    .foregroundStyle(FinFlowColor.ink)
                Text(FinFlowFormat.weekday(group.day))
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textTertiary)

                Spacer(minLength: FinFlowLayout.tightSpacing)

                if expense > 0 {
                    Text("支 \(FinFlowFormat.money(expense))")
                        .font(FinFlowFont.caption)
                        .monospacedDigit()
                        .foregroundStyle(FinFlowColor.expense)
                }
                if income > 0 {
                    Text("收 \(FinFlowFormat.money(income))")
                        .font(FinFlowFont.caption)
                        .monospacedDigit()
                        .foregroundStyle(FinFlowColor.income)
                }
            }
            .padding(.top, FinFlowLayout.moduleSpacing)
            .padding(.bottom, FinFlowLayout.tightSpacing)

            ForEach(group.entries.indices, id: \.self) { entryIndex in
                let entry = group.entries[entryIndex]
                rowLink(entry)
                    .ffStaggeredAppear(min(index * 2 + entryIndex, 8))

                if entry.id != group.entries.last?.id {
                    Rectangle()
                        .fill(FinFlowColor.hairline)
                        .frame(height: 0.8)
                        .padding(.leading, FinFlowLayout.rowIconSize + FinFlowLayout.groupSpacing)
                }
            }
        }
    }

    @ViewBuilder
    private func rowLink(_ entry: LedgerEntry) -> some View {
        let link = NavigationLink(value: LedgerRoute(id: entry.id)) {
            LedgerRow(entry: entry, now: now)
                .padding(.vertical, FinFlowLayout.groupSpacing)
                .contentShape(Rectangle())
        }
        .buttonStyle(FFPressableStyle(pressedScale: 0.985, pressedOpacity: 0.72))
        .accessibilityHint("展开账单详情")

        if #available(iOS 18.0, *) {
            link.matchedTransitionSource(id: entry.id, in: zoomNamespace)
        } else {
            link
        }
    }

    @ViewBuilder
    private func zoomDestination<Destination: View>(
        _ destination: Destination,
        id: UUID
    ) -> some View {
        if #available(iOS 18.0, *) {
            destination.navigationTransition(.zoom(sourceID: id, in: zoomNamespace))
        } else {
            destination
        }
    }

    private var emptyState: some View {
        VStack(spacing: FinFlowLayout.groupSpacing) {
            Image(systemName: hasActiveFilters ? "line.3.horizontal.decrease.circle" : "tray")
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(FinFlowColor.textTertiary)
            Text(hasActiveFilters ? "没有匹配的账单" : "这个月还没有账单")
                .font(FinFlowFont.label)
                .foregroundStyle(FinFlowColor.ink)
            Text(hasActiveFilters ? "换个关键词或重置筛选再看看。" : "点击下方 + 记录一笔收支，或切换到日历查看每日分布。")
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, FinFlowSpacing.xl)
    }

    // MARK: Derived data

    private var monthBounds: (start: Date, end: Date) {
        FinanceCalculator.monthBounds(containing: anchorMonth, calendar: calendar)
    }

    private var hasActiveFilters: Bool {
        kindFilter != .all || categoryFilterID != nil || !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var selectedCategoryLabel: String {
        guard let categoryFilterID,
              let category = categories.first(where: { $0.id == categoryFilterID }) else {
            return "全部分类"
        }
        return category.name
    }

    private var filteredCategoryPool: [Category] {
        switch kindFilter {
        case .all:
            return categories
        case .expense:
            return categories.filter { $0.kind == .expense }
        case .income:
            return categories.filter { $0.kind == .income }
        case .transfer:
            return []
        }
    }

    private var allEntries: [LedgerEntry] {
        transactions.map(LedgerEntry.transaction) + transfers.map(LedgerEntry.transfer)
    }

    private var filteredEntries: [LedgerEntry] {
        let bounds = monthBounds
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        return allEntries.filter { entry in
            guard entry.date >= bounds.start, entry.date < bounds.end else { return false }
            guard kindFilter.matches(entry.kind) else { return false }

            if let categoryFilterID {
                guard case .transaction(let transaction) = entry,
                      transaction.category?.id == categoryFilterID else { return false }
            }

            if mode == .calendar,
               !calendar.isDate(entry.date, inSameDayAs: selectedDay) {
                return false
            }

            if !query.isEmpty {
                guard searchableText(for: entry).contains(query) else { return false }
            }

            return true
        }
        .sorted { lhs, rhs in
            if lhs.date != rhs.date { return lhs.date > rhs.date }
            return lhs.createdAt > rhs.createdAt
        }
    }

    private var groupedEntries: [DayGroup] {
        let grouped = Dictionary(grouping: filteredEntries) { entry in
            calendar.startOfDay(for: entry.date)
        }
        return grouped.keys.sorted(by: >).map { day in
            DayGroup(day: day, entries: grouped[day] ?? [])
        }
    }

    private struct DayGroup: Identifiable {
        let day: Date
        let entries: [LedgerEntry]

        var id: Date { day }
    }

    private var visibleTotals: PeriodSummary {
        var summary = PeriodSummary()
        for entry in filteredEntries {
            guard case .transaction(let transaction) = entry else { continue }
            switch transaction.kind {
            case .income:
                summary.income += transaction.amount
                summary.transactionCount += 1
            case .expense:
                summary.expense += transaction.amount
                summary.transactionCount += 1
            case .transfer:
                break
            }
        }
        return summary
    }

    private func searchableText(for entry: LedgerEntry) -> String {
        switch entry {
        case .transaction(let transaction):
            let parts = [
                transaction.note,
                transaction.category?.name ?? "未分类",
                transaction.account?.name ?? "日常记账",
                transaction.kind.title,
                transaction.tags.joined(separator: " "),
                FinFlowFormat.money(transaction.amount)
            ]
            return parts.joined(separator: " ").lowercased()
        case .transfer(let transfer):
            let parts = [
                transfer.note,
                "转账",
                transfer.fromAccount?.name ?? "",
                transfer.toAccount?.name ?? "",
                FinFlowFormat.money(transfer.amount)
            ]
            return parts.joined(separator: " ").lowercased()
        }
    }

    // MARK: Calendar helpers

    private struct DayMarker {
        var hasExpense = false
        var hasIncome = false
        var hasTransfer = false
        var expense: Decimal = .zero
        var income: Decimal = .zero

        var summaryLabel: String {
            var parts: [String] = []
            if income > 0 { parts.append("收 \(FinFlowFormat.money(income))") }
            if expense > 0 { parts.append("支 \(FinFlowFormat.money(expense))") }
            return parts.joined(separator: " · ")
        }

        var accessibilityValue: String {
            let label = summaryLabel
            return label.isEmpty ? "无账单" : label
        }
    }

    private var dayMarkers: [Date: DayMarker] {
        let bounds = monthBounds
        var markers: [Date: DayMarker] = [:]

        for transaction in transactions {
            guard transaction.date >= bounds.start, transaction.date < bounds.end else { continue }
            let day = calendar.startOfDay(for: transaction.date)
            var marker = markers[day] ?? DayMarker()
            switch transaction.kind {
            case .expense:
                marker.hasExpense = true
                marker.expense += transaction.amount
            case .income:
                marker.hasIncome = true
                marker.income += transaction.amount
            case .transfer:
                break
            }
            markers[day] = marker
        }

        for transfer in transfers {
            guard transfer.date >= bounds.start, transfer.date < bounds.end else { continue }
            let day = calendar.startOfDay(for: transfer.date)
            var marker = markers[day] ?? DayMarker()
            marker.hasTransfer = true
            markers[day] = marker
        }

        return markers
    }

    private var weekdaySymbols: [String] {
        let base = ["日", "一", "二", "三", "四", "五", "六"]
        let first = calendar.firstWeekday - 1
        return (0..<7).map { base[(first + $0) % 7] }
    }

    private func daysInMonth(startingAt monthStart: Date) -> [Date] {
        let range = calendar.range(of: .day, in: .month, for: monthStart) ?? 1..<29
        return range.compactMap { day in
            calendar.date(byAdding: .day, value: day - 1, to: monthStart)
        }
    }

    private func leadingBlankCount(for monthStart: Date) -> Int {
        let weekday = calendar.component(.weekday, from: monthStart)
        return (weekday - calendar.firstWeekday + 7) % 7
    }

    private func entry(for id: UUID) -> LedgerEntry? {
        if let transaction = transactions.first(where: { $0.id == id }) {
            return .transaction(transaction)
        }
        if let transfer = transfers.first(where: { $0.id == id }) {
            return .transfer(transfer)
        }
        return nil
    }

    // MARK: Actions

    private func selectKindFilter(_ option: EntryKindFilter) {
        kindFilter = option

        if option == .transfer {
            categoryFilterID = nil
            return
        }

        if let categoryFilterID,
           let category = categories.first(where: { $0.id == categoryFilterID }) {
            let mismatched = (option == .expense && category.kind != .expense)
                || (option == .income && category.kind != .income)
            if mismatched {
                self.categoryFilterID = nil
            }
        }
    }

    private func resetFilters() {
        kindFilter = .all
        categoryFilterID = nil
        searchText = ""
    }

    private func shiftMonth(_ delta: Int) {
        guard let shifted = calendar.date(byAdding: .month, value: delta, to: monthBounds.start) else { return }
        FinFlowHaptics.selection()
        withAnimation(reduceMotion ? nil : FinFlowMotion.selection) {
            anchorMonth = shifted
            selectedDay = defaultSelectedDay(for: shifted)
        }
    }

    private func jumpToCurrentMonth() {
        FinFlowHaptics.selection()
        withAnimation(reduceMotion ? nil : FinFlowMotion.selection) {
            anchorMonth = now
            selectedDay = calendar.startOfDay(for: now)
        }
    }

    private func defaultSelectedDay(for month: Date) -> Date {
        let bounds = FinanceCalculator.monthBounds(containing: month, calendar: calendar)
        let monthEntries = allEntries.filter { entry in
            entry.date >= bounds.start && entry.date < bounds.end
        }

        // Prefer the most recent day that actually has entries so the calendar
        // opens on meaningful data rather than an empty today cell.
        if let latestDate = monthEntries.map(\.date).max() {
            if calendar.isDate(latestDate, inSameDayAs: now) {
                return calendar.startOfDay(for: now)
            }
            return calendar.startOfDay(for: latestDate)
        }

        if calendar.isDate(month, equalTo: now, toGranularity: .month) {
            return calendar.startOfDay(for: now)
        }
        return bounds.start
    }
}
