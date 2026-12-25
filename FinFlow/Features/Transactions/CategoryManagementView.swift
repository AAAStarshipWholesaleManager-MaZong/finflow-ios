import SwiftData
import SwiftUI

struct CategoryManagementView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Category.sortOrder) private var categories: [Category]

    @State private var editorTarget: CategoryEditorTarget?
    @State private var pendingDelete: Category?
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            List {
                categorySection(for: .expense)
                categorySection(for: .income)
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(FinFlowColor.groupedBackground.ignoresSafeArea())
            .navigationTitle("分类管理")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("完成") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        editorTarget = .new(.expense)
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("新增分类")
                }
            }
            .sheet(item: $editorTarget) { target in
                CategoryEditorSheet(target: target)
            }
            .confirmationDialog(
                "删除这个分类？",
                isPresented: Binding(
                    get: { pendingDelete != nil },
                    set: { if !$0 { pendingDelete = nil } }
                ),
                titleVisibility: .visible
            ) {
                if let category = pendingDelete {
                    Button("删除“\(category.name)”", role: .destructive) {
                        delete(category)
                    }
                }
                Button("取消", role: .cancel) { pendingDelete = nil }
            }
            .alert("操作失败", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("好", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    @ViewBuilder
    private func categorySection(for kind: TransactionKind) -> some View {
        Section {
            ForEach(categories(for: kind)) { category in
                categoryRow(category)
            }
        } header: {
            Text(L10n.format("%@分类", L10n.string(kind.title)))
                .font(FinFlowFont.caption)
        }
    }

    private func categories(for kind: TransactionKind) -> [Category] {
        categories.filter { $0.kind == kind }
    }

    private func categoryRow(_ category: Category) -> some View {
        let tint = Color(hexString: category.colorHex)

        return Button {
            editorTarget = .edit(category)
        } label: {
            CategoryManageRow(category: category, tint: tint)
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            if !category.isDefault {
                Button(role: .destructive) {
                    pendingDelete = category
                } label: {
                    Label("删除", systemImage: "trash")
                }
            }
        }
    }

    private func delete(_ category: Category) {
        guard !category.isDefault else { return }
        modelContext.delete(category)
        do {
            try modelContext.save()
            pendingDelete = nil
            FinFlowHaptics.success()
        } catch {
            modelContext.rollback()
            errorMessage = "删除分类失败，请稍后重试。"
        }
    }
}

private struct CategoryManageRow: View {
    let category: Category
    let tint: Color

    var body: some View {
        HStack(spacing: FinFlowLayout.groupSpacing) {
            Image(systemName: category.icon)
                .font(.system(size: 15, weight: .regular))
                .foregroundStyle(FinFlowColor.textSecondary)
                .frame(width: 24)

            Text(category.name)
                .font(FinFlowFont.label)
                .foregroundStyle(FinFlowColor.ink)

            Spacer(minLength: FinFlowLayout.tightSpacing)

            Circle()
                .fill(tint)
                .frame(width: 7, height: 7)
                .opacity(0.85)

            if category.isDefault {
                Text("默认")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
            }
        }
        .contentShape(Rectangle())
    }
}

private enum CategoryEditorTarget: Identifiable {
    case new(TransactionKind)
    case edit(Category)

    var id: String {
        switch self {
        case .new(let kind): "new-\(kind.rawValue)"
        case .edit(let category): "edit-\(category.id.uuidString)"
        }
    }
}

private struct CategoryEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Category.sortOrder) private var allCategories: [Category]

    let target: CategoryEditorTarget

    @State private var name: String
    @State private var kind: TransactionKind
    @State private var icon: String
    @State private var colorHex: String
    @State private var errorMessage: String?

    private static let iconChoices = [
        "fork.knife", "tram.fill", "bag.fill", "basket.fill", "gamecontroller.fill",
        "house.fill", "cross.case.fill", "book.fill", "laptopcomputer", "airplane",
        "gift.fill", "ellipsis.circle.fill", "banknote.fill", "briefcase.fill",
        "chart.line.uptrend.xyaxis", "wallet.pass.fill"
    ]

    private static let colorChoices = [
        "#2563EB", "#5AC8FA", "#8B5CF6", "#8B7B69",
        "#A65555", "#586A86", "#D97706", "#6F7680"
    ]

    init(target: CategoryEditorTarget) {
        self.target = target
        switch target {
        case .new(let kind):
            _name = State(initialValue: "")
            _kind = State(initialValue: kind)
            _icon = State(initialValue: "tag")
            _colorHex = State(initialValue: "#2563EB")
        case .edit(let category):
            _name = State(initialValue: category.name)
            _kind = State(initialValue: category.kind)
            _icon = State(initialValue: category.icon)
            _colorHex = State(initialValue: category.colorHex)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("名称") {
                    TextField("", text: $name)
                        .accessibilityLabel("名称")
                        .font(FinFlowFont.body)
                        .foregroundStyle(FinFlowColor.ink)
                }

                if case .new = target {
                    Section("类型") {
                        Picker("类型", selection: $kind) {
                            ForEach([TransactionKind.expense, .income]) { option in
                                Text(LocalizedStringKey(option.title)).tag(option)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                }

                Section("图标") {
                    LazyVGrid(
                        columns: Array(repeating: GridItem(.flexible(), spacing: FinFlowLayout.tightSpacing), count: 5),
                        spacing: FinFlowLayout.tightSpacing
                    ) {
                        ForEach(Self.iconChoices, id: \.self) { choice in
                            Button {
                                icon = choice
                                FinFlowHaptics.selection()
                            } label: {
                                Image(systemName: choice)
                                    .font(.system(size: 17, weight: .regular))
                                    .foregroundStyle(icon == choice ? FinFlowColor.brandInk : FinFlowColor.textSecondary)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 40)
                                    .background(
                                        RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                                            .fill(icon == choice ? FinFlowColor.brand.opacity(0.12) : Color.clear)
                                    )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(choice)
                            .accessibilityAddTraits(icon == choice ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, FinFlowLayout.microSpacing)
                }

                Section("颜色") {
                    LazyVGrid(
                        columns: Array(repeating: GridItem(.flexible(), spacing: FinFlowLayout.groupSpacing), count: 8),
                        spacing: FinFlowLayout.tightSpacing
                    ) {
                        ForEach(Self.colorChoices, id: \.self) { hex in
                            Button {
                                colorHex = hex
                                FinFlowHaptics.selection()
                            } label: {
                                Circle()
                                    .fill(Color(hexString: hex))
                                    .frame(width: 26, height: 26)
                                    .overlay(
                                        Circle()
                                            .strokeBorder(FinFlowColor.ink, lineWidth: colorHex == hex ? 2 : 0)
                                            .padding(-4)
                                    )
                                    .frame(width: 36, height: 36)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("颜色 \(hex)")
                            .accessibilityAddTraits(colorHex == hex ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, FinFlowLayout.microSpacing)
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .font(FinFlowFont.caption)
                            .foregroundStyle(FinFlowColor.expense)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(FinFlowColor.groupedBackground.ignoresSafeArea())
            .navigationTitle(LocalizedStringKey(isEditing ? "编辑分类" : "新增分类"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("保存") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(24)
            .presentationBackground(FinFlowColor.groupedBackground)
        }
    }

    private var isEditing: Bool {
        if case .edit = target { return true }
        return false
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        switch target {
        case .new:
            let nextOrder = (allCategories.map(\.sortOrder).max() ?? -1) + 1
            modelContext.insert(
                Category(
                    name: trimmed,
                    kind: kind,
                    icon: icon,
                    colorHex: colorHex,
                    isDefault: false,
                    sortOrder: nextOrder
                )
            )
        case .edit(let category):
            category.name = trimmed
            category.icon = icon
            category.colorHex = colorHex
        }

        do {
            try modelContext.save()
            FinFlowHaptics.success()
            dismiss()
        } catch {
            modelContext.rollback()
            errorMessage = "保存失败，请稍后重试。"
        }
    }
}
