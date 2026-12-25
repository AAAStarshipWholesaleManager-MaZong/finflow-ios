import SwiftUI
import UIKit

/// Composable bank-card face built from a card-kit background, a neutral issuer
/// mark and live account metadata. The card always keeps the fixed 1.585:1
/// ID-1-like ratio; text is laid out by SwiftUI and never baked into the image.
struct BankCardView<Trailing: View>: View {
    let presentation: BankCardPresentation
    let trailing: Trailing

    @Environment(\.finFlowHideAmounts) private var hideAmounts

    init(
        presentation: BankCardPresentation,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.presentation = presentation
        self.trailing = trailing()
    }

    private var theme: CardThemeID { presentation.theme }

    private var primaryText: Color { theme.primaryText }
    private var secondaryText: Color { theme.secondaryText }

    var body: some View {
        Color.clear
            .aspectRatio(1.585, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .overlay {
                cardContent
                    .dynamicTypeSize(.medium ... .xLarge)
            }
            .clipShape(RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.50),
                                Color.white.opacity(0.06),
                                primaryText.opacity(0.22)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.75
                    )
                    .allowsHitTesting(false)
            }
            .shadow(color: Color.black.opacity(0.13), radius: 12, y: 6)
            .accessibilityElement(children: .contain)
    }

    private var cardContent: some View {
        ZStack {
            backgroundArt

            LinearGradient(
                colors: [
                    Color.white.opacity(0.10),
                    Color.clear,
                    Color.black.opacity(0.16)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(alignment: .leading, spacing: 0) {
                topRow

                Spacer(minLength: 8)

                balanceChip

                Spacer(minLength: 8)

                bottomRow
            }
            .padding(18)
        }
    }

    @ViewBuilder
    private var backgroundArt: some View {
        if theme == .custom,
           let data = presentation.customArtworkData,
           let image = UIImage(data: data) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
            // Artwork is user-supplied, so add a scrim to keep white text legible.
            LinearGradient(
                colors: [
                    Color.black.opacity(0.58),
                    Color.black.opacity(0.20),
                    Color.black.opacity(0.64)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        } else {
            Image(presentation.backgroundAssetName)
                .resizable()
                .scaledToFill()
        }
    }

    private var topRow: some View {
        HStack(alignment: .top, spacing: 10) {
            issuerMark

            VStack(alignment: .leading, spacing: 2) {
                Text(presentation.issuerDisplayName)
                    .font(.system(.headline, design: .default, weight: .semibold))
                    .foregroundStyle(primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)

                Text(topSubtitle)
                    .font(.system(.caption2, design: .default, weight: .medium))
                    .foregroundStyle(secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }

            Spacer(minLength: FinFlowLayout.tightSpacing)

            Image(systemName: "wave.3.right")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(primaryText.opacity(0.82))
                .accessibilityHidden(true)

            trailing
        }
    }

    private var topSubtitle: String {
        var parts = [presentation.cardTypeTitle, presentation.currencyCode]
        if let hint = presentation.issuerSubtitle {
            parts.append(hint)
        }
        return parts.joined(separator: " · ")
    }

    @ViewBuilder
    private var issuerMark: some View {
        if let asset = presentation.issuerLogoAssetName,
           UIImage(named: asset) != nil {
            Image(asset)
                .resizable()
                .scaledToFit()
                .frame(width: 34, height: 34)
                .clipShape(Circle())
        } else {
            Image(systemName: presentation.issuerDisplayName == presentation.cardTypeTitle
                  ? "creditcard.fill"
                  : "building.columns.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(primaryText)
                .frame(width: 34, height: 34)
                .background(Circle().fill(primaryText.opacity(0.14)))
                .overlay(Circle().strokeBorder(primaryText.opacity(0.24), lineWidth: 0.6))
        }
    }

    private var balanceChip: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text("账户余额")
                    .font(.system(.caption2, design: .default, weight: .medium))
                    .foregroundStyle(secondaryText)
                MoneyText(
                    amount: presentation.balance,
                    sign: .none,
                    font: .system(.subheadline, design: .default, weight: .semibold),
                    color: primaryText
                )
                .lineLimit(1)
                .minimumScaleFactor(0.65)
            }

            HStack(spacing: 4) {
                Image(systemName: presentation.connectionStatus.symbolName)
                    .font(.system(size: 9, weight: .semibold))
                Text(presentation.cardStatusLine)
                    .font(.system(.caption2, design: .default, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(presentation.connectionStatus.isConnected ? primaryText : secondaryText)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(theme.overlayFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(theme.overlayStroke, lineWidth: 0.6)
        )
    }

    private var bottomRow: some View {
        HStack(alignment: .bottom, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(bottomPrimary)
                    .font(.system(.headline, design: .default, weight: .semibold))
                    .foregroundStyle(primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.68)
                    .monospacedDigit()
                Text(bottomSecondary)
                    .font(.system(.caption2, design: .default, weight: .medium))
                    .foregroundStyle(secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }

            Spacer(minLength: FinFlowLayout.tightSpacing)

            if presentation.network != .unknown {
                Text(presentation.network.badgeText)
                    .font(.system(.caption, design: .default, weight: .bold))
                    .tracking(0.6)
                    .foregroundStyle(primaryText)
                    .lineLimit(1)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(theme.overlayFill)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(theme.overlayStroke, lineWidth: 0.7)
                    )
                    .accessibilityLabel(presentation.network.accessibilityLabel)
            }
        }
    }

    private var bottomPrimary: String {
        if let tail = presentation.maskedTail {
            return tail
        }
        return presentation.accountName
    }

    private var bottomSecondary: String {
        if presentation.maskedTail != nil {
            return presentation.accountNote.isEmpty ? presentation.accountName : presentation.accountNote
        }
        return presentation.accountNote.isEmpty ? "尾号未记录" : presentation.accountNote
    }
}

extension BankCardView where Trailing == EmptyView {
    init(presentation: BankCardPresentation) {
        self.init(presentation: presentation) { EmptyView() }
    }
}

/// Small card-art thumbnail used in account pickers. Keeps the same 1.585:1
/// ratio and theme artwork without repeating the full card metadata.
struct BankCardThumbnail: View {
    let presentation: BankCardPresentation

    var body: some View {
        Image(presentation.backgroundAssetName)
            .resizable()
            .scaledToFill()
            .frame(width: 76, height: 48)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.35), lineWidth: 0.6)
            )
            .accessibilityHidden(true)
    }
}
