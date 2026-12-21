# FinFlow design-QA preview

This folder is a **browser mirror** of the FinFlow Home and add-entry sheet, used to review layout, hierarchy, light/dark tokens and compact widths without Xcode. It is not part of the iOS target and is not a replacement for the native app.

Open `index.html` directly in a browser. Prefer a viewport of at least 1200 px wide so the QA notes sit beside the phone.

## Useful query parameters

| Parameter | Example | Effect |
| --- | --- | --- |
| `embed=1` | `index.html?embed=1` | Removes the device frame and QA notes; fills the viewport for screenshots |
| `theme=dark` | `index.html?embed=1&theme=dark` | Dark tokens |
| `view=add` | `index.html?view=add` | Opens the add-entry sheet |
| `kind=income\|transfer` | `index.html?view=add&kind=transfer` | Initial sheet type |
| `view=pulse` | `index.html?view=pulse` | Opens the finance-pulse sheet |
| `view=transactions\|statistics\|profile` | `index.html?view=statistics` | Placeholder tab |
| `hide=1` | `index.html?hide=1` | Starts with amounts masked |
| `w`, `h` | `…&w=375&h=812` | Phone CSS dimensions |

Interactions: Dock tabs, avatar, bell, eye, quick actions, add sheet type switch, category tiles, trend range, sheet close buttons and scrim. The add sheet now accepts a typed amount; saving an expense/income updates the mirror's in-memory Home totals and recent row (running total: ¥28,560 − 35 = ¥28,525). `?amount=35` prefills the amount for the add view. This state is not persisted and is only a browser mirror of the native app.

Serve it locally with:

```bash
node serve.mjs   # http://127.0.0.1:4173/
```

## Screenshots

The organized native evidence set is in [`native/`](native/README.md): Home light/dark, add-entry empty/filled/transfer/dark, the current **Statistics placeholder** light/dark, bottom-navigation crops, and the operation GIF/MP4. `native/README.md` records provenance and the explicit note that Statistics is a Phase 1 placeholder.

`screenshots/native-*` are the earlier **real iOS Simulator captures** from GitHub Actions (macOS 26, Xcode 26.6, iOS 26.5 Simulator, iPhone 17 Pro), kept as original copies:

- `native-home-light.png`, `native-home-dark.png`
- `native-add-expense-light.png` — empty form, disabled save
- `native-add-filled-light.png` — ¥35 prefilled, enabled glass save button
- `native-add-transfer-light.png`
- `native-add-expense-dark.png`

The remaining `screenshots/*.png` files are browser QA renders (the mirror in this folder) and supplementary only:

- `home-light.png`, `home-dark.png` — 393 × 852
- `home-full-light.png`, `home-dark-full.png` — full page at height 2080
- `add-light.png`, `add-top-light.png`, `add-dark.png`, `add-transfer-light.png`
- `pulse-light.png`, `transactions-placeholder.png`, `home-hidden-amounts.png`
- `home-375.png`, `home-430.png` — compact and large iPhone widths

## Note on fonts and glass

Browser fonts are system fallbacks; the native app uses SF Pro / the system Chinese face. The browser mirror approximates Liquid Glass with `backdrop-filter`; the iOS app uses `.glassEffect`, `GlassEffectContainer`, `.buttonStyle(.glass)` and `.buttonStyle(.glassProminent)` on iOS 26, and a clearly separated material fallback below iOS 26.

## Regenerating the icon sprite

`icons.js` is generated from `lucide-static` and checked in. To regenerate it, install `lucide-static` under `.tools/node_modules` and run:

```bash
node build-icons.mjs
```

The icon SVG files are from Lucide (ISC licence). The shipping iOS app uses SF Symbols, not these files.
