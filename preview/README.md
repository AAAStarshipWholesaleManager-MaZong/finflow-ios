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

Interactions: Dock tabs, avatar, bell, eye, balance card (static in this mirror), quick actions, add sheet type switch, category tiles, trend range, sheet close buttons and scrim.

## Screenshots

`screenshots/` holds the images inspected during Phase 1:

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
