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
                ForEach([TransactionKind.expense, .income]) { kind in
                    Section {
                        ForEach(categories.filter { $0.kind == kind }) { category in
                            Button {
                                editorTarget = .edit(category)
                            } label: {
                                HStack(spacing: FinFlowLayout.groupSpacing) {
                                    Image(systemName: category.icon)
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(Color(hexString: category.colorHex))
                                        .frame(width: 36, height: 36)
                                        .background(
                                            RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                                                .fill(Color(hexString: category.colorHex).opacity(0.12))
                                        )
                                    Text(category.name)
                                        .font(FinFlowFont.label)
                                        .foregroundStyle(FinFlowColor.ink)
                                    Spacer()
                                    if category.isDefault {
                                        Text("默认")
                                            .font(FinFlowFont.caption)
                                            .foregroundStyle(FinFlowColor.textTertiary)
                                    }
                                }
                                .contentShape(Rectangle())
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
                    } header: {
                        Text("\(kind.title)分类")
                            .font(FinFlowFont.caption)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(FinFlowColor.background.ignoresSafeArea())
            .navigationTitle("分类管理")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("完成") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        editorTarget = .new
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
            } message: {
                Text("使用该分类的账单会变成“未分类”，账单本身不会被删除。")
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
        "#F97316", "#3B82F6", "#EC4899", "#14B8A6", "#8B5CF6", "#64748B",
        "#EF4444", "#6366F1", "#0EA5E9", "#22C55E", "#F59E0B", "#10B981"
    ]

    init(target: CategoryEditorTarget) {
        self.target = target
        switch target {
        case .new(let kind):
            _name = State(initialValue: "")
            _kind = State(initialValue: kind)
            _icon = State(initialValue: "tag.fill")
            _colorHex = State(initialValue: "#10B981")
        case .edit(let category):
            _name = State(initialValue: category.name)
            _kind = State(initialValue: category.kind)
            _icon = State(initialValue: category.icon)
            _colorHex = State(initialValue: category.colorHex)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: FinFlowLayout.moduleSpacing) {
                    VStack(alignment: .leading, spacing: FinFlowLayout.tightSpacing) {
                        Text("名称")
                            .font(FinFlowFont.caption)
                            .foregroundStyle(FinFlowColor.textSecondary)
                        TextField("分类名称", text: $name)
                            .font(FinFlowFont.body)
                            .foregroundStyle(FinFlowColor.ink)
                            .padding(FinFlowLayout.groupSpacing)
                            .ffInputCard()
                    }

                    if case .new = target {
                        Picker("类型", selection: $kind) {
                            ForEach([TransactionKind.expense, .income]) { option in
                                Text(option.title).tag(option)
                            }
                        }
                        .pickerStyle(.segmented)
                    }

                    VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
                        Text("图标")
                            .font(FinFlowFont.caption)
                            .foregroundStyle(FinFlowColor.textSecondary)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: FinFlowLayout.tightSpacing), count: 4), spacing: FinFlowLayout.tightSpacing) {
                            ForEach(Self.iconChoices, id: \.self) { choice in
                                Button {
                                    icon = choice
                                    FinFlowHaptics.selection()
                                } label: {
                                    Image(systemName: choice)
                                        .font(.system(size: 17, weight: .semibold))
                                        .foregroundStyle(Color(hexString: colorHex))
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 46)
                                        .background(
                                            RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                                                .fill(icon == choice ? Color(hexString: colorHex).opacity(0.14) : FinFlowColor.surface)
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                                                .strokeBorder(icon == choice ? Color(hexString: colorHex).opacity(0.6) : FinFlowColor.hairline, lineWidth: icon == choice ? 1.2 : 0.8)
                                        )
                                }
                                .buttonStyle(FFPressableStyle())
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
                        Text("颜色")
                            .font(FinFlowFont.caption)
                            .foregroundStyle(FinFlowColor.textSecondary)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: FinFlowLayout.tightSpacing), count: 6), spacing: FinFlowLayout.tightSpacing) {
                            ForEach(Self.colorChoices, id: \.self) { hex in
                                Button {
                                    colorHex = hex
                                    FinFlowHaptics.selection()
                                } label: {
                                    Circle()
                                        .fill(Color(hexString: hex))
                                        .frame(width: 34, height: 34)
                                        .overlay(
                                            Circle()
                                                .strokeBorder(FinFlowColor.surface, lineWidth: colorHex == hex ? 3 : 0)
                                        )
                                        .frame(height: 44)
                                }
                                .buttonStyle(FFPressableStyle())
                                .accessibilityLabel("颜色 \(hex)")
                                .accessibilityAddTraits(colorHex == hex ? .isSelected : [])
                            }
                        }
                    }

                    if let errorMessage {
                        Text(errorMessage)
                            .font(FinFlowFont.caption)
                            .foregroundStyle(FinFlowColor.expense)
                    }
                }
                .padding(.horizontal, FinFlowLayout.pageHorizontal)
                .padding(.top, FinFlowSpacing.md)
                .padding(.bottom, FinFlowSpacing.xl)
            }
            .background(FinFlowColor.background.ignoresSafeArea())
            .navigationTitle(isEditing ? "编辑分类" : "新增分类")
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
            .presentationCornerRadius(32)
            .presentationBackground(FinFlowColor.background)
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
