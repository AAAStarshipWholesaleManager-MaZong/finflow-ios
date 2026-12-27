import SwiftUI
import UIKit

/// Composable bank-card face built from a card-kit background, an SVG issuer
/// mark and real account data. The card always keeps the fixed 1.585:1
/// ID-1-like ratio; no full PAN, CVV, PIN or expiry fields exist in the model.
///
/// Card anatomy follows the supplied bank-card references: bank logo + bank name
/// + English name top-left, card type top-right, the amount directly in the
/// number slot without a "balance" label, masked tail bottom-left and the real
/// card-network mark bottom-right. Connection status is intentionally not
/// printed on the card face.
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
            .shadow(color: Color.black.opacity(0.15), radius: 12, y: 6)
            .accessibilityElement(children: .contain)
    }

    private var cardContent: some View {
        ZStack {
            backgroundArt

            LinearGradient(
                colors: [
                    Color.white.opacity(0.10),
                    Color.clear,
                    Color.black.opacity(0.18)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(alignment: .leading, spacing: 0) {
                topRow

                Spacer(minLength: 10)

                MoneyText(
                    amount: presentation.balance,
                    sign: .none,
                    font: .system(size: 26, weight: .semibold),
                    color: primaryText
                )
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .accessibilityLabel(
                    hideAmounts
                        ? "金额已隐藏"
                        : "余额 \(FinFlowFormat.money(presentation.balance))"
                )

                Spacer(minLength: 10)

                bottomRow
            }
            .padding(18)
        }
    }

    @ViewBuilder
    private var backgroundArt: some View {
        if let palette = theme.palette {
            CardBrandArtwork(palette: palette)
        } else if theme == .custom,
           let data = presentation.customArtworkData,
           let image = UIImage(data: data) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
            LinearGradient(
                colors: [
                    Color.black.opacity(0.58),
                    Color.black.opacity(0.22),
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

            VStack(alignment: .leading, spacing: 1) {
                Text(presentation.issuerDisplayName)
                    .font(.system(.headline, design: .default, weight: .semibold))
                    .foregroundStyle(primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)

                Text(presentation.issuerEnglishName)
                    .font(.system(size: 9, weight: .medium))
                    .tracking(0.7)
                    .foregroundStyle(secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
            }

            Spacer(minLength: 6)

            VStack(alignment: .trailing, spacing: 2) {
                Text("\(presentation.cardTypeEnglishTitle) \(L10n.string(presentation.cardTypeTitle)) · \(presentation.currencyCode)")
                    .font(.system(.caption2, design: .default, weight: .medium))
                    .foregroundStyle(secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)

                HStack(spacing: 2) {
                    Image(systemName: "wave.3.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(primaryText.opacity(0.86))
                        .accessibilityHidden(true)
                    trailing
                }
            }
        }
    }

    @ViewBuilder
    private var issuerMark: some View {
        if let asset = presentation.issuerLogoAssetName,
           let logoImage = UIImage(named: asset) {
            // Issuer marks come in both square emblems and horizontal
            // wordmarks. Fit either into the same 68 × 34 slot so the bank
            // name beside it stays readable and no real logo is clipped.
            let logoSize = logoImage.size
            let aspect = (logoSize.width > 0 && logoSize.height > 0)
                ? logoSize.width / logoSize.height
                : 1
            let logoWidth = min(68, 34 * aspect)
            let logoHeight = logoWidth / max(aspect, 0.01)
            Image(asset)
                .resizable()
                .scaledToFit()
                .frame(width: logoWidth, height: logoHeight)
                .accessibilityHidden(true)
        } else {
            Image(systemName: "building.columns.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(primaryText)
                .frame(width: 36, height: 36)
                .background(Circle().fill(primaryText.opacity(0.14)))
                .overlay(Circle().strokeBorder(primaryText.opacity(0.24), lineWidth: 0.6))
        }
    }

    private var bottomRow: some View {
        HStack(alignment: .bottom, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(bottomPrimary)
                    .font(.system(size: 17, weight: .semibold))
                    .tracking(presentation.maskedTail == nil ? 0 : 2.0)
                    .monospacedDigit()
                    .foregroundStyle(primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                if presentation.maskedTail != nil {
                    Text(presentation.accountName)
                        .font(.system(.caption2, design: .default, weight: .medium))
                        .foregroundStyle(secondaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }

            Spacer(minLength: 6)

            networkMark
        }
    }

    @ViewBuilder
    private var networkMark: some View {
        if let asset = presentation.network.logoAssetName {
            if presentation.network.logoUsesTemplate {
                Image(asset)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(primaryText)
                    .frame(maxWidth: 62, maxHeight: 26, alignment: .trailing)
                    .accessibilityLabel(presentation.network.accessibilityLabel)
            } else {
                Image(asset)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 66, maxHeight: 30, alignment: .trailing)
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
        Group {
            if let palette = presentation.theme.palette {
                CardBrandArtwork(palette: palette)
            } else {
                Image(presentation.backgroundAssetName)
                    .resizable()
                    .scaledToFill()
            }
        }
        .frame(width: 76, height: 48)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Color.white.opacity(0.35), lineWidth: 0.6)
        )
        .accessibilityHidden(true)
    }
}
