---
name: GoScope
description: Read-only OpenCode Go allowance meter for the macOS menu bar.
colors:
  signal-amber: "#FF9500"
  signal-amber-dark: "#FF9F0A"
  meter-blue: "#0A84FF"
  meter-fill: "#0066CC"
  meter-fill-dark: "#0A6AD6"
  link: "#0066CC"
  link-dark: "#4DA3FF"
  fresh-green: "#34C759"
  fresh-green-dark: "#30D158"
  stopped-red: "#FF3B30"
  stopped-red-dark: "#FF453A"
  ink: "#1D1D1F"
  ink-dark: "#F5F5F7"
  ink-secondary: "#6E6E73"
  ink-secondary-dark: "rgba(235, 235, 245, 0.6)"
  ink-tertiary: "rgba(60, 60, 67, 0.42)"
  separator: "rgba(60, 60, 67, 0.13)"
  cell-empty: "rgba(60, 60, 67, 0.14)"
  inset: "rgba(120, 120, 128, 0.10)"
  surface: "rgba(250, 250, 250, 0.9)"
  surface-dark: "rgba(38, 38, 40, 0.86)"
  notice-amber-bg: "rgba(255, 149, 0, 0.12)"
  notice-amber-ink: "#8A5300"
  notice-red-bg: "rgba(255, 59, 48, 0.10)"
  notice-red-ink: "#B3261E"
typography:
  display:
    fontFamily: "-apple-system, BlinkMacSystemFont, 'SF Pro Text', 'Helvetica Neue', sans-serif"
    fontSize: 26px
    fontWeight: 600
    lineHeight: 1.1
    letterSpacing: -0.02em
    fontFeature: "tnum"
  headline:
    fontFamily: "-apple-system, BlinkMacSystemFont, 'SF Pro Text', 'Helvetica Neue', sans-serif"
    fontSize: 15px
    fontWeight: 600
    lineHeight: 1.25
    letterSpacing: -0.01em
  title:
    fontFamily: "-apple-system, BlinkMacSystemFont, 'SF Pro Text', 'Helvetica Neue', sans-serif"
    fontSize: 13px
    fontWeight: 600
    lineHeight: 1.3
    letterSpacing: -0.01em
  body:
    fontFamily: "-apple-system, BlinkMacSystemFont, 'SF Pro Text', 'Helvetica Neue', sans-serif"
    fontSize: 12px
    fontWeight: 400
    lineHeight: 1.35
  label:
    fontFamily: "-apple-system, BlinkMacSystemFont, 'SF Pro Text', 'Helvetica Neue', sans-serif"
    fontSize: 11px
    fontWeight: 400
    lineHeight: 1.4
    fontFeature: "tnum"
  micro:
    fontFamily: "-apple-system, BlinkMacSystemFont, 'SF Pro Text', 'Helvetica Neue', sans-serif"
    fontSize: 11px
    fontWeight: 500
    lineHeight: 1.3
rounded:
  panel: 12px
  control: 7px
  icon-target: 5px
  cell: 1px
  pill: 999px
spacing:
  gap: 2px
  micro: 4px
  tight: 7px
  base: 9px
  inset: 14px
  frame: 16px
components:
  panel:
    backgroundColor: "{colors.surface}"
    textColor: "{colors.ink}"
    rounded: "{rounded.panel}"
    width: 360px
  panel-dark:
    backgroundColor: "{colors.surface-dark}"
    textColor: "{colors.ink-dark}"
    rounded: "{rounded.panel}"
    width: 360px
  meter-cell:
    backgroundColor: "{colors.cell-empty}"
    rounded: "{rounded.cell}"
    height: 4px
  meter-cell-projection:
    backgroundColor: "rgba(255, 149, 0, 0.2)"
    rounded: "{rounded.cell}"
    height: 4px
  button-primary:
    backgroundColor: "{colors.meter-fill}"
    textColor: "#FFFFFF"
    typography: "{typography.body}"
    rounded: "{rounded.control}"
    padding: "6px 14px"
  button-primary-dark:
    backgroundColor: "{colors.meter-fill-dark}"
    textColor: "#FFFFFF"
    typography: "{typography.body}"
    rounded: "{rounded.control}"
    padding: "6px 14px"
  button-icon:
    textColor: "{colors.ink-secondary}"
    rounded: "{rounded.icon-target}"
    size: 28px
  footer-link:
    textColor: "{colors.link}"
    typography: "{typography.body}"
    rounded: "{rounded.control}"
    padding: "7px 0"
  notice-amber:
    backgroundColor: "{colors.notice-amber-bg}"
    textColor: "{colors.notice-amber-ink}"
    typography: "{typography.label}"
    rounded: "{rounded.control}"
    padding: "6px 9px"
  notice-red:
    backgroundColor: "{colors.notice-red-bg}"
    textColor: "{colors.notice-red-ink}"
    typography: "{typography.label}"
    rounded: "{rounded.control}"
    padding: "6px 9px"
---

# GoScope Design System

<!-- impeccable:design-map -->
Name: GoScope
Colors: primary: signal-amber #FF9500; secondary: meter-blue #0A84FF; tertiary: fresh-green #34C759; neutral: ink #1D1D1F; primary: signal-amber-dark #FF9F0A; secondary: meter-fill #0066CC (+19 more in the sidecar)
Fonts: -apple-system (display, headline, title, body, label, micro)
Spacing: gap 2px, micro 4px, tight 7px, base 9px, inset 14px, frame 16px
Radius: panel 12px, control 7px, icon-target 5px, cell 1px, pill 999px
Elevation:
- Window shadow — system-provided, outside the content, the only shadow in the system.
- Hairline — 0.5 pt at 13 % ink; separates the footer and the panel edge.
- Inset — a tonal fill, not an elevation; used for help and disclosures.
- One plane.
- Shadow belongs to the window.
- Hierarchy is ink and size, not elevation.
Don't:
- Don't put a percentage in the menu bar label.
- Don't merge meter percentages with export dollars into one claimed number.
- Don't show a time-to-limit date; show a range and a confidence word.
- Don't add a third accent, a gradient, or an illustration.
- Don't stack cards, add inner shadows, or lift content off the panel.
- Don't animate layout, height, or the panel itself.
Do:
- Do present the three windows at equal weight; the reader compares, the design does not rank.
- Do show freshness in every data state, and date the last reading when it is not today.
- Do draw the forecast on the same 5 % scale as the value, as outlined cells.
- Do keep Signal Amber for attention and the monthly window only.
- Do pair every colour with a word; no state is colour-only.
- Do use system materials, system type, SF Symbols, and stock control shapes.
- Do keep every animation to transform and opacity, and honour Reduce Motion.
- Do keep text at 11 pt or larger.
Full: .impeccable/design-full.md (read a section when you need its detail)
