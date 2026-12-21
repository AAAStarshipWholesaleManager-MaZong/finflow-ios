import SwiftUI

struct FinancePulseSheet: View {
    let items: [PulseItem]

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                FinFlowSheetHeader(
                    title: "财务动态",
                    subtitle: "基于本机账单实时计算，不读取银行或支付平台数据。",
                    closeAccessibilityLabel: "关闭财务动态",
                    onClose: { dismiss() }
                )

                if items.isEmpty {
                    emptyState
                } else {
                    VStack(spacing: 0) {
                        ForEach(items) { item in
                            row(item)

                            if item.id != items.last?.id {
                                Rectangle()
                                    .fill(FinFlowColor.hairline)
                                    .frame(height: 0.8)
                                    .padding(.leading, 64)
                            }
                        }
                    }
                    .background(
                        FinFlowColor.surface,
                        in: RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous)
                            .strokeBorder(FinFlowColor.hairline.opacity(0.78), lineWidth: 0.8)
                    )
                    .shadow(color: FinFlowColor.cardShadow, radius: 18, x: 0, y: 8)
                }

                HStack(spacing: 6) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 9, weight: .semibold))
                    Text("FinFlow 不会上传你的账单数据。")
                        .font(.system(size: 10.5, weight: .medium))
                }
                .foregroundStyle(FinFlowColor.textTertiary)
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, FinFlowLayout.pageHorizontal)
            .padding(.top, FinFlowSpacing.xs)
            .padding(.bottom, FinFlowSpacing.xl)
        }
        .background(FinFlowColor.background.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(32)
        .presentationBackground(FinFlowColor.background)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "checkmark.circle")
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(FinFlowColor.textTertiary)
            Text("暂时没有新的动态")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(FinFlowColor.ink)
            Text("记录更多账单后，这里会出现按真实数据计算的消费变化。")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(FinFlowColor.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 30)
        .padding(.horizontal, 16)
        .ffInputCard(radius: FinFlowRadius.container)
    }

    private func row(_ item: PulseItem) -> some View {
        let tint = toneTint(item.tone)

        return HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle().fill(tint.opacity(0.12))
                Image(systemName: item.symbol)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(tint)
            }
            .frame(width: 40, height: 40)

            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(FinFlowColor.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(item.detail)
                    .font(.system(size: 12.5, weight: .regular))
                    .foregroundStyle(FinFlowColor.textSecondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 14)
        .accessibilityElement(children: .combine)
    }

    private func toneTint(_ tone: PulseTone) -> Color {
        switch tone {
        case .positive: FinFlowColor.brandInk
        case .neutral: FinFlowColor.neutralAccent
        case .caution: FinFlowColor.warning
        }
    }
}
