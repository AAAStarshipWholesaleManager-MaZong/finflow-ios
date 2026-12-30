# FinFlow Design System — SwiftUI Liquid Glass & Motion

FinFlow's visual language: cold graphite neutrals, electric blue and glacier cyan accents, a black-gold hero card, and tactile motion designed for iOS.

## Color

Design tokens live in `FinFlow/DesignSystem/FinFlowTheme.swift` (`FinFlowColor`).

- Background: light `#F4F6F8`, dark `#090C10`.
- Surface / grouped surface / elevated / muted variants for cards and sheets.
- Ink: light `#11151A`, dark `#F5F7FA`; secondary and tertiary text tokens.
- Brand: obsidian black in light mode, ivory in dark mode; brand ink electric blue.
- Semantic: income cool ocean blue, expense coral red, transfer blue, warning amber. Green is avoided in app-controlled chrome; bank/wallet card themes retain brand colors only inside card artwork.
- Hero card: black lacquer with champagne gold engraving, gold foil ribbons and a ghosted serif monogram.
- Dynamic tokens resolve through `UIColor` traits so light/dark changes update live.

### Card themes

- Original art: obsidian, deep ocean, cobalt orbit, titanium, emerald architecture, pearl linework, polyhedral, graphite, heritage red.
- Procedural brand palettes (`CardBrandThemes.swift`): ICBC red, CCB blue, ABC green, BOC red, BOCOM blue, CMB red, CITIC red, Ping An orange, PSBC green, SPDB blue, CGB red, WeChat Pay green, Alipay blue — each with gradient base, glow, geometric motif (arcs/waves/rings/bubbles/blocks).

## Typography & spacing

- System fonts via `FinFlowFont` semantic roles (amount hero, title, body, caption, label, strong).
- Monospaced digits for amounts.
- Spacing scale: 4 / 8 / 12 / 16 / 24 / 32 / 40 pt; page horizontal gutter 20 pt; grouped sheet rhythm.
- Radius tokens: container 28, card 24, control 14, compact tile 14.

## Liquid Glass

`FinFlowGlass.swift` wraps iOS 26 Liquid Glass:

- `.glassEffect(.regular)` / `.glassEffect(.regular.interactive(), in:)` on interactive surfaces.
- `GlassEffectContainer` grouping helper.
- `.buttonStyle(.glass)` / `.glassProminent` for header controls and save button.
- Reduce Transparency falls back to opaque system surfaces; iOS 17–25 uses `ultraThinMaterial` with edge highlights.
- Native UIKit `UITabBar` bridged through `UIViewRepresentable` renders the floating glass bar and lens; a separate SwiftUI glass `+` button sits beside it.

Content, text and charts stay on solid or lightly tinted surfaces so financial data remains legible.

## Motion & interaction

`FinFlowInteractions.swift`, `FinFlowLoadingSystem.swift`, `BalanceCard.swift`:

| Pattern | Implementation |
| --- | --- |
| Press feedback | `FFPressableStyle` with scale/overshoot and haptic vocabulary |
| Staggered entrance | `.ffStaggeredAppear(index)` spring cadence |
| 3D tilt + sheen | `FFTiltPanel` and `HomeCardTiltModifier` with Perspective, dynamic shadow and Canvas sheen |
| Card hero animation | 30 fps Canvas: engraved arcs, gold foil ribbons, drifting glows, tilt parallax |
| Fluid surface morph | `FFFluidPanel` matched geometry capsule ↔ panel |
| Elastic drawers | `FFElasticDrawer` with rubber-band resistance and velocity snap |
| Glow border | `FFGlowBorder` rotating angular gradient with bloom |
| Launch | Breathing mark, aperture arcs, wordmark reveal |
| Unlock / sign-in reveal | Frozen snapshot → rising document sheet → circular opening, guarded to one active reveal |
| Auth background | Breathing light pools only; login-method switch moves the pools and shifts color |
| Tab switching | Asymmetric opacity/scale transition with smooth/snappy springs |

Animations respect **Reduce Motion** (static fallbacks); Reduce Transparency and Dynamic Type are honored.

## Components

- `MoneyText` with hide-amounts environment.
- `FFSectionHeader`, `FlowField`, `FFProgressBar`, `GlassCircleIconButton`, `FinFlowDivider`.
- `ProfileArchPanel`/`ProfileArchShape` glass header, `FinFlowAvatarView`, glass settings cards and red sign-out pill.
- `BillImportPreviewView`, `PendingItemsView`, `BalanceCalibrationView`, `CardTailMappingView`, `ShortcutGuideView`, `AccountInitializationView`.
- `FinFlowLoadingOverlay` and `FinFlowBreathingMark` shared across auth, Face ID and loading states.

## Accessibility

- VoiceOver labels and identifiers on controls and test hooks.
- Reduce Motion pauses Canvas animations and removes large transitions.
- Haptics only for selection/success/medium feedback; no audio-only signals.
- Dynamic type constrained where needed for dense card layouts while text scales elsewhere.
