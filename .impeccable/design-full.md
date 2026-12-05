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

## Overview

"The Calibrated Meter."

GoScope is a meter, not a dashboard. The popover presents three usage windows at
equal weight, each as a percentage and a track of twenty cells worth five percent
each. The number is the subject; the track is its calibration. Nothing else in the
panel competes for that role.

The voice is precise, quiet, and plain-spoken. Sentences state what a thing is and
stop. State is named rather than implied: refreshing, stale, offline, at the limit,
rejected key, no Go access. The system prefers one honest number over a composed
impression, and a range with a confidence word over a fabricated date.

Density is deliberate but low. A data state is 209–379 pt tall at 360 pt wide,
sized to its contents rather than padded to a fixed frame. Surfaces are translucent,
borders are hairlines, and motion is limited to a reading arriving.

**Confirmed anti-references:** the SaaS usage dashboard (rounded metric cards, a
gradient headline, three progress bars with no history); the terminal or hacker
readout (monospace, green-on-black, ASCII bars); any gauge that turns the number
into ornament.

**Key Characteristics:**
- Three windows at equal weight, never one promoted over the others.
- Twenty cells of five percent as the only repeated geometry.
- One amber, reserved for attention and the monthly window.
- System type, system controls, system materials.
- Every state named, dated, and given a next action.

## Colors

**Frosted Graphite** — a translucent near-white ground, graphite ink, and one
Signal Amber that never appears by accident.

### Primary — Signal Amber

**Signal Amber** (`#FF9500`, `#FF9F0A` in dark). The system's only owned accent. It
marks the monthly window's approach, its projected range at reset, and states that
need attention without being failures: stale readings and a key that cannot read Go
usage. It is fill and outline, never text on the panel ground.

### Secondary — Meter Blue

**Meter Blue** (`#0A84FF`). The system accent used for filled cells and the focus
ring. Text-link and button fills use darker variants for contrast: **Link Blue**
(`#0066CC`, `#4DA3FF` dark) and **Fill Blue** (`#0066CC`, `#0A6AD6` dark, always with
white text).

### Tertiary — Status

**Fresh Green** (`#34C759`, `#30D158` dark) is the freshness dot and nothing else.
**Stopped Red** (`#FF3B30`, `#FF453A` dark) means a window is exhausted or a key was
rejected. It is never decorative.

### Neutral — Frosted Graphite

The ground is a translucent near-white (`rgba(250, 250, 250, 0.9)`; dark
`rgba(38, 38, 40, 0.86)`) over a 34 px blur at 180 % saturation. Ink is
`#1D1D1F` (dark `#F5F5F7`); secondary ink is `#6E6E73` (dark 60 % white). Separators
sit at 13 % ink, empty cells at 14 %, and inset fields at a 10 % neutral fill.

### Named Rules

- **Amber is attention, not failure.** Failure is red; amber says "look here".
- **One amber per state.** Never amber and red in the same row.
- **Blue is the meter.** Filled cells are blue in every window; only the projection
  and the near-limit monthly cells carry amber.
- **Colour never carries a meaning alone.** Every coloured state also has a word.

## Typography

**Display and body:** SF Pro Text via the system stack, falling back to
`-apple-system`, `BlinkMacSystemFont`, `Helvetica Neue`, sans-serif. There is one
family; hierarchy is size, weight, and ink.

**Character:** numbers first. The percentage is the largest thing in the panel and
never moves horizontally as it changes, because every figure is tabular.

### Hierarchy

| Role | Size | Weight | Notes |
|---|---|---|---|
| Display | 26 px | 600 | Percentage value, −0.02 em, tabular figures |
| Headline | 15 px | 600 | Empty and error state titles |
| Title | 13 px | 600 | Product wordmark |
| Body | 12 px | 400 | Buttons, percent sign, inline copy |
| Label | 11 px | 400 | Window names, reset times, freshness, help |

The percent sign is 12 px and secondary ink, set beside the 26 px figure with a 1 px
gap — the number is the message, the unit is a whisper.

### Named Rules

- **Tabular always.** Any figure that can change uses `font-variant-numeric: tabular-nums`.
- **Nothing below 11 pt.** 11 px is the panel floor, matching the macOS small-text size.
- **Weight carries state, not size.** A changed value does not grow; it counts.

## Layout

The popover is a single 360 pt column with 16 pt side padding and a 0.5 pt hairline
above the footer. Height is content-driven, so a calm state is short and a warning
state is taller; the footer always sits directly under the last section.

Three rows stack at equal weight. Each row is: name and percentage on one line,
the twenty-cell track below it, then an 11 pt meta line carrying the reset time
(and, for the monthly window, the projection). Rows are separated by 14 pt of air,
not by rules or cards.

The track is always twenty cells, 4 pt tall with 2 pt gaps and 1 pt corners. The
same scale serves the live value and the projection, so a forecast cell sits exactly
where that percentage would sit.

Spacing runs 2 / 4 / 7 / 9 / 14 / 16 pt. There is no responsive reflow: the popover
has one width, and its height follows content.

## Elevation & Depth

The panel is one plane. Depth comes from the translucent material, its saturation,
and a single hairline edge. The window's shadow is the system's — the window server
draws it for the panel, and the content itself casts nothing.

Inset regions (the help panel) use a 10 % neutral fill, never a border and never an
inner shadow. There are no stacked cards, no raised chips, no hover lift.

**Shadow Vocabulary**
- **Window shadow** — system-provided, outside the content, the only shadow in the system.
- **Hairline** — 0.5 pt at 13 % ink; separates the footer and the panel edge.
- **Inset** — a tonal fill, not an elevation; used for help and disclosures.

**Named Rules**
- **One plane.** Content never rises off the panel.
- **Shadow belongs to the window.** Never draw a shadow inside the popover.
- **Hierarchy is ink and size, not elevation.**

## Shapes

Rounded rectangles, with radius scaled to the thing being rounded: 12 pt for the
panel, 7 pt for buttons, notices, and the help inset, 5 pt for icon hit areas, 1 pt
for meter cells, and a full pill for prototype chrome only.

The cell track is the only repeated geometry and the only element that reads as a
scale. Status dots are 6 pt circles; the refreshing spinner is 9 pt. Nothing else is
circular or bevelled.

## Components

**Popover panel.** A 360 pt translucent surface, 12 pt corners, one hairline edge,
content-sized height. Dark and light are equal citizens. It never scrolls; if the
content does not fit, the content is wrong.

**Window row.** Name (11 pt secondary) and value (26 pt display) on one baseline,
track beneath, meta line beneath that. Monthly adds a projection line: "At reset
85–95 %" with "Medium confidence" opposite. States: normal, near limit (amber cells
from 85 %), at limit (100 % red, no projection), insufficient history ("At reset —").

**Cell track** — the signature component. Twenty 4 pt cells on a 2 pt gap. Filled
cells are Meter Blue; the last cells turn Signal Amber as the monthly window
approaches its limit. Projection cells are a 20 % amber fill with a 1 pt amber inset
ring, so they read as outline, not as solid usage. Newly filled cells rise 180 ms
with a 9 ms stagger after a refresh.

**Projection line.** Sits under the monthly track: a bold range in ink, a
confidence disclosure opposite in 11 pt secondary. The disclosure is a real button
with an info glyph and an inline help panel; stale and offline carry their own
"Low confidence" variant with the reason stated first.

**Primary button.** Fill Blue with white 12 pt text, 7 pt corners, 6 × 14 pt
padding. Used for one action per state only: Refresh when empty, Open Settings on a
key error.

**Icon button.** A 28 pt hit target with a 13 pt SF Symbol, secondary ink, 5 pt
corners. Refresh and Settings. No filled or bordered variants.

**Notice.** An 11 pt line on a tinted 7 pt inset — amber for stale or permission,
red for a reached limit. Holds one sentence and, when useful, one inline button.

**Footer.** A hairline, then an "Open Dashboard" link in Link Blue and a Settings
gear pushed right. The only navigation in the popover.

## Do's and Don'ts

- Do present the three windows at equal weight; the reader compares, the design does not rank.
- Do show freshness in every data state, and date the last reading when it is not today.
- Do draw the forecast on the same 5 % scale as the value, as outlined cells.
- Do keep Signal Amber for attention and the monthly window only.
- Do pair every colour with a word; no state is colour-only.
- Do use system materials, system type, SF Symbols, and stock control shapes.
- Do keep every animation to transform and opacity, and honour Reduce Motion.
- Do keep text at 11 pt or larger.
- Don't put a percentage in the menu bar label.
- Don't merge meter percentages with export dollars into one claimed number.
- Don't show a time-to-limit date; show a range and a confidence word.
- Don't add a third accent, a gradient, or an illustration.
- Don't stack cards, add inner shadows, or lift content off the panel.
- Don't animate layout, height, or the panel itself.
