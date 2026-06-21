# Open Island Design Reference

This document captures the UI target for Pomodrop: match the installed Open Island app on this machine as closely as the product allows.

## Reference Evidence

- Installed app inspected: `/Applications/Open Island.app`
- Installed version: `1.1.3`, build `72`
- Bundle identifier: `app.openisland.OpenIsland`
- Runtime screenshot inspected locally on June 21, 2026.
- Runtime window tree: transparent `AXSystemDialog` overlay at top center, `576 x 448` pt in the observed state.
- Installed defaults observed:
  - `appearance.island.v8.settingsProfile = topBar`
  - `appearance.island.v8.topBar.centerLabel = agentAction`
  - `appearance.island.v8.topBar.rightSlot = count`
  - `appearance.island.v8.topBar.stateIndicator = animatedDot`
  - `appearance.island.v8.topBar.usageDisplay = compact`
  - `appearance.island.v8.topBar.sessionGroup = none`
  - `appearance.island.v8.topBar.sessionSort = attention`
  - `appearance.island.v8.topBar.completedStaleThreshold = fiveMinutes`
  - `app.hapticFeedbackEnabled = false`
  - `watch.notification.enabled = true`
- Public source inspected for constants:
  - `Sources/OpenIslandApp/Views/V6NotchContent.swift`
  - `Sources/OpenIslandApp/Views/UnifiedBars.swift`
  - `Sources/OpenIslandApp/Views/IslandPanelView.swift`
  - `Sources/OpenIslandApp/V6ClosedPillShape.swift`
  - `Sources/OpenIslandApp/OpenedIslandSurfaceShape.swift`
  - `Sources/OpenIslandApp/NotchShape.swift`
  - `Sources/OpenIslandApp/OverlayPanelController.swift`
  - `Sources/OpenIslandApp/OverlayUICoordinator.swift`
  - `Sources/OpenIslandApp/AppModel.swift`

## High-Level Design

Open Island is not a card floating below the menu bar. It is a notch/top-bar surface.

The closed state is a black shape fused to the top edge of the display. On a notched MacBook display, it visually merges with the physical notch. On external displays, it becomes a top-center black pill with a flat top and rounded bottom.

The UI is intentionally quiet:

- Black ink surface.
- Warm off-white text and glyphs.
- Tiny status glyph on the left.
- Optional compact status/count on the right.
- No large title, timer, progress bar, or descriptive copy in the closed state.
- Expanded content appears inside the same black surface, not in a separate floating card.

## Core Geometry

### Window and Panel

- The AppKit panel is always the opened size. It does not resize between closed and opened states.
- The panel background is transparent. SwiftUI draws only the visible island shape inside it.
- Panel level is `statusBar`.
- Panel style is borderless non-activating.
- Panel is pinned across spaces and full screen: `fullScreenAuxiliary`, `canJoinAllSpaces`, `ignoresCycle`, `stationary`.
- Shadow is handled by layout insets, not default AppKit shadow.
- Opened shadow insets:
  - Horizontal: `18` pt each side.
  - Bottom: `22` pt.
- Closed shadow constants exist but the current fixed opened-size window uses opened insets.

### Opened Panel Width

- Notched display opened content width: `540` pt.
- Top-bar/external display opened content width: `520` pt.
- Notification panel width: `620` pt.
- Actual window width adds `18 + 18` pt horizontal insets.
  - Observed local overlay window width: `576` pt, matching `540 + 36`.

### Closed Height

- On notched displays, closed height equals the screen safe-area top inset.
- On non-notched displays, closed height equals the top status bar height, with a fallback of `24` pt.
- External display simulated notch size:
  - Width: `190` pt.
  - Height: `38` pt.

### Closed Width

- MacBook/notched layout:
  - Closed pill width is `physicalNotchWidth + 88`.
  - The `88` pt is two `44` pt side reserves.
- External/top-bar layout:
  - Width is content-driven.
  - Minimum width: `70` pt.
  - Internal horizontal padding equals `height / 2`.
  - Minimum gap between center content and right slot: `6` pt.

## Shapes

### Closed Shape

Use `V6ClosedPillShape`:

- Flat top edge flush with the top of the display.
- Rounded bottom corners.
- Default bottom corner radius: `height / 2`.
- This is not a fully rounded rectangle. The top corners are square/flat because the shape is meant to connect to the menu bar or physical notch.

### Opened Shape

Use `OpenedIslandSurfaceShape`:

- Notch profile:
  - Uses `NotchShape`.
  - Concave top corners to blend with the physical MacBook notch.
  - `openedTopRadius = 22`.
  - `openedBottomRadius = 22`.
- Top-bar profile:
  - Reuses `V6ClosedPillShape` with bottom radius `22`.
  - Still anchored to the top edge.

## Palette

### Base

- Ink: `#0d0d0f`
- Paper: `#f1ead9`

Use paper through opacity rather than pure white in most text:

- Primary closed glyph/count: paper at roughly `0.72` to `1.0`.
- Secondary labels: paper or white at `0.25` to `0.58`.
- Dividers: white at `0.045` to `0.055`.
- Opened shape stroke: white at `0.07`.

### Status Tints

- Waiting aggregate: `#e7a762`
- Waiting for approval: `#f4a4a4`
- Waiting for answer: `#ffd58a`
- Running: `#6ea7ff`
- Completed: `#6fb982`
- Inactive/idle: paper at about `0.35` to `0.38`.

### Agent Brand Colors

Open Island also carries per-agent brand colors. The binary/source exposed this palette:

- `#d97742`
- `#4aa3df`
- `#42e86b`
- `#ffb547`
- `#ff6b9f`
- `#c084fc`
- `#6e9fff`
- `#fca5a5`
- `#7a5cff`
- `#fde047`

## Closed State

### Layout

The closed state is `V6ClosedPill`.

MacBook/notched layout:

- Left: `UnifiedBars` glyph, fixed `24 x 24`.
- Center: physical notch area, no text label.
- Right: optional right slot.
- Horizontal padding: `height / 2`.
- Width locked to `physicalNotchWidth + 88`.

External/top-bar layout:

- Left: `UnifiedBars` glyph, fixed `24 x 24`.
- Optional center label after a `6` pt leading gap.
- Spacer with minimum `6` pt.
- Optional right slot.
- Width grows from intrinsic content, minimum `70` pt.
- Content animates with timing curve `(0.4, 0, 0.2, 1)` over `0.45s`.

### UnifiedBars Glyph

The left glyph is not an SF Symbol. It is a custom animated `Canvas`.

Canonical geometry:

- Box: `24 x 24`.
- Three bars.
- Bar width: `2.5` pt.
- Bar columns at x positions `5.25`, `10.75`, `16.25`.
- Bars are rounded capsules.
- Tint defaults to paper `#f1ead9`.

Modes:

- Idle:
  - Three short bars.
  - Heights: `3`, `5`, `3`.
  - Middle bar breathes over `2.8s`.
- Running:
  - Wave animation.
  - Column height cycles: `4 -> 12 -> 4`, `6 -> 14 -> 6`, `4 -> 10 -> 4`.
  - Period: `0.9s`.
  - Stagger: `0.15s`.
- Waiting:
  - Outer bars tall.
  - Middle bar hidden.
  - Outer bars cross-pulse.
  - Period: `1.8s`.
  - Opacity range: `0.55` to `1.0`.

Closed mode priority:

- If any surfaced session needs attention, show waiting.
- Else if any surfaced session is running, show running.
- Else show idle.

For Pomodrop, use this same priority idea:

- Running timer: running bars.
- Paused/idle timer: idle bars.
- Attention-needed state, if introduced later: waiting bars.

### Right Slot

Right slot options:

- Count.
- Agents grid.
- None.

The installed app is currently using count.

Count rendering:

- Text visually appears as a times-sign followed by the count, for example the installed app showed a count in the form `times 31`.
- Font: system, `11` pt, semibold, monospaced.
- Color: paper at `0.72`.
- Fixed-size horizontal text.
- Intrinsic width is calculated from digit count so it does not wrap.

Agents grid rendering:

- One rounded square per surfaced session.
- Balanced rows by count:
  - 1: `[1]`
  - 2: `[2]`
  - 3: `[3]`
  - 4: `[2, 2]`
  - 5: `[3, 2]`
  - 6: `[3, 3]`
  - 7: `[4, 3]`
  - 8: `[4, 4]`
  - 9: `[3, 3, 3]`
  - 10 or more: first 7 plus one overflow cell, displayed as `[4, 4]`.
- One or two rows:
  - Cell: `8` pt.
  - Gap: `2` pt.
  - Radius: `1.5` pt.
- Three rows:
  - Cell: `6` pt.
  - Gap: `1.5` pt.
  - Radius: `1` pt.
- Running cells are full brand color.
- Idle cells use brand color at `0.22`.
- Waiting cells pulse opacity `0.35` to `1.0` over `0.7s`.
- Overflow cell uses paper at `0.14` with `+N` monospaced text.

### Center Label

Only show the center label on external/top-bar layout. Suppress it on MacBook/notch layout.

Rendering:

- Font: system, `11.5` pt, medium, monospaced.
- Color: paper.
- Fixed-size horizontal text.
- Intrinsic width: `text.count * 7.3 + 10`.

Options:

- Off.
- Session name.
- Agent plus action.

For Pomodrop, do not put the full timer in the closed MacBook state. If a label is needed, keep it external-display only and short.

## Opened State

### Header

Header height equals closed island height.

Header buttons:

- Speaker/mute.
- Settings gear.
- Power.
- Button size: `22 x 22`.
- Spacing: `8` pt.
- Icon font: system `10` pt, semibold.
- Icon tint: white at `0.62`, or orange at `0.92` for muted.
- Background: white at `0.08` in a circle.

Header padding:

- Notch-aware layout: horizontal `46` pt, top `2` pt.
- Top-bar layout: horizontal `18` pt, top `2` pt.
- Notch-aware header reserves the physical notch lane and lays usage chips into visible left/right lanes.

Usage chips:

- Displayed only when usage display is compact.
- Capsule fill: white at `0.055`.
- Stroke: white at `0.06`.
- Horizontal padding: `8` pt.
- Vertical padding: `4` pt.
- Spacing between chips: `7` pt.
- Provider title font: `11` pt semibold.
- Window label font: `10.5` pt semibold monospaced.
- Percent font: `11.5` pt bold monospaced.
- Percent color:
  - Under 70: green at `0.95`.
  - 70 to 89: orange at `0.95`.
  - 90 and above: red at `0.95`.

### Content Layout

Opened content is not card-based. It is a dense scan list inside the black surface.

- Main opened content `VStack` spacing: `8`.
- Session list side inset:
  - Notch-aware: `46` pt.
  - Top-bar/external: `16` pt.
- Session list max height: `560` pt.
- Max visible rows for sizing: `6`.
- Empty state height: `108` pt.
- List rows have zero spacing between them.

Session panel header:

- Height: `36` pt.
- Title: uppercase `SESSIONS`.
- Font: system `10.5` pt, semibold, monospaced.
- Tracking: `1.4`.
- Color: paper at `0.55`.
- Header metrics use small colored dots and monospaced counts.
- Bottom divider: white at `0.055`, `1` px/pt.

Session panel footer:

- Clear `10` pt height.
- Top divider: white at `0.055`.

## Session Rows

Rows are full-width scan rows, not rounded cards.

Base row behavior:

- Estimated base height: `40` pt.
- Top padding: `11` pt.
- Bottom padding: `11` pt, or `8` pt when detail is open.
- Horizontal summary spacing: `10` pt.
- Top divider: white at `0.045`.
- Hover fill:
  - Normal: white at `0.04`.
  - Actionable: white at `0.06`.
- Inactive opacity: `0.7`.
- Row tap jumps back to the relevant session.

Typography:

- Headline font:
  - Notification row: `13.2` pt semibold.
  - Normal row: `13.2` pt semibold.
  - Actionable row: `13.8` pt semibold.
- Prompt line: `11.2` pt medium.
- Activity line: `11` pt medium.
- Age badge: `10.5` pt medium monospaced.
- Agent badge: `10.5` pt semibold monospaced.
- Side badge: `10.5` pt medium monospaced.

Status indicators:

- Animated dot:
  - `9 x 9` circle in a `10 x 24` frame.
  - Runs at 30 fps through `TimelineView`.
  - Running/actionable pulse scales to `1.18`.
  - Shadow radius moves from `4` to `7`.
- Bar:
  - Width `4` pt.
  - Height `28` pt normally, `34` pt actionable.
  - Radius `2.5`.
- Glyph:
  - SF Symbols:
    - Approval: `exclamationmark.triangle.fill`.
    - Answer: `questionmark.circle.fill`.
    - Running: `circle.dashed`.
    - Completed: `checkmark.circle.fill`.
  - Font: `12` pt semibold.
- Tint:
  - Simple `8 x 8` circle.

Badges:

- Agent badge:
  - Horizontal padding `8` pt.
  - Vertical padding `3` pt.
  - Capsule fill uses brand tint at `0.13` in list and `0.08` in notification.
  - Capsule stroke uses brand tint at `0.35` in list and `0.24` in notification.
- Side badge:
  - White fill at `0.06` in list and `0.045` in notification.

Detail toggle:

- Chevron-down icon.
- Font: `10` pt bold.
- Frame: `28 x 28`.
- Circular fill opacity:
  - Closed: `0.02`.
  - Open: `0.045`.
  - Hovered closed: `0.055`.
  - Hovered open: `0.075`.
- Rotates `180` degrees when open.
- Animation: ease in/out `0.2s`.

## Action Areas

### Approval

Approval content is embedded inside the session row.

- Title: `12.5` pt semibold, paper at `0.86`.
- Command preview:
  - Font: `11.5` pt semibold monospaced.
  - Color: paper at `0.78`.
  - Container radius: `7`.
  - Fill: white at `0.045`.
  - Padding: horizontal `10`, vertical `7`.
- Affected path:
  - Font: `10.5` pt medium.
  - Color: paper at `0.42`.
- Buttons:
  - HStack spacing: `8`.
  - Font: `11.8` pt semibold.
  - Radius: `10`.
  - Padding: horizontal `13`, vertical `8`.
  - Secondary: white fill around `0.065`, paper text.
  - Warning: orange fill, white text.
  - Primary: paper fill, black text at `0.88`.

### Question

Question content is also embedded inside the row.

- Outer radius: `10`.
- Outer fill: white at `0.03`.
- Outer stroke: white at `0.05`.
- Padding: horizontal `10`, vertical `8`.
- Main prompt title:
  - Font: `13` pt semibold.
  - Color: waiting-for-answer tint.
- Question text:
  - Font: `12` pt medium.
  - Color: white at `0.88`.
- Option rows:
  - Vertical list, spacing `4`.
  - Row radius: `8`.
  - Button row padding: horizontal `11`, vertical `5`.
  - Number pill: `22 x 20`, radius `5`.
  - Option label: `12.2` pt medium.
  - Option description: `10.5` pt.
  - Selected option fill: paper at `0.10`.
  - Selected number fill: paper at `0.88`.
  - Selected number text: black at `0.82`.
  - Selected stroke: paper at `0.36`.
  - Hover fill: white at `0.065`.
  - Hover stroke: white at `0.13`.
- Freeform/reply fields:
  - Field height: `30` pt for global reply.
  - Text field font: system `13`.
  - Placeholder: white at `0.35`.
  - Container radius: `10`.
  - Fill: white at `0.035`.
  - Stroke: white at `0.055`.

### Completion

Completion content is an embedded rounded surface.

- Container radius: `10`.
- Fill:
  - Notification: white at `0.035`.
  - List: white at `0.045`.
- Stroke:
  - Notification: white at `0.06`.
  - List: white at `0.08`.
- Markdown max scroll height: `160` pt.
- Markdown text:
  - Font size: `13.5`.
  - Weight: medium.
  - Color: white at `0.88`.
- Inline code:
  - Font size: `12.5`, monospaced.
  - Background: white at `0.08`.
- Code block:
  - Padding: `10`.
  - Radius: `6`.
  - Background: white at `0.08`.
- Reply input:
  - Text field height: `32`.
  - Horizontal padding: `14`.
  - Vertical padding: `10`.
  - Send icon: `arrow.up.circle.fill`, `24` pt.

## Motion and Interaction

Open Island uses small, fast, tactile motion.

- Open animation: spring response `0.42`, damping `0.8`.
- Close animation: smooth duration `0.3`.
- Pop animation: spring response `0.3`, damping `0.5`.
- Opened surface remains mounted for `0.36s` after close so the fade/morph can complete.
- Closed hover scale: `1.028`.
- Popping scale: `1.04`.
- Hover-open delay: `0.15s`.
- Hover-open can trigger haptic feedback, but this install has haptics disabled.
- Boot animation:
  - Wait `0.5s`.
  - Open.
  - Close after `1.5s` if still in boot-open reason.
- Notification completion cards auto-collapse after `10s` unless pointer is inside.
- Hover-opened non-notification surface auto-collapses on mouse leave.
- Notification cards require pointer entry before mouse-leave auto-collapse if the card is auto-dismissible.

## Settings and Personalization Model

Open Island separates appearance by display profile:

- MacBook notch profile.
- External display/top-bar profile.

Runtime profile is chosen from overlay placement:

- Notched screen: notch profile.
- External/non-notched screen: top-bar profile.

Appearance controls:

- Right slot:
  - Count.
  - Agents.
  - None.
- Center label:
  - Agent plus action.
  - Session name.
  - Off.
- Usage:
  - Compact.
  - Hidden.
- Session state indicator:
  - Animated dot.
  - Bar.
  - Glyph.
  - Tint.
- Session grouping:
  - None.
  - State.
  - Agent.
  - Project.
- Session sorting:
  - Attention.
  - Last update.
- Done timeout:
  - Never.
  - 20 min.
  - 10 min.
  - 5 min.
  - 2 min.

## Current Pomodrop Gap

Current Pomodrop UI does not yet match Open Island:

- Current compact state is `204 x 38`, fully rounded, and includes phase title, remaining time, a status chip, chevron, and a bottom progress strip.
- Open Island closed state is notch/top-bar native: flat top, rounded bottom, tiny left glyph, optional right slot, no descriptive title, no timer, no progress strip.
- Current expanded state is `326 x 142` with a compact Pomodoro control panel.
- Open Island opened state is a wider top-attached surface: about `540` pt content width on notch displays, dense header/list/content rows, and icon-only header controls.
- Current shadow and border are card-like. Open Island is almost pure black with a subtle `0.07` white stroke only on the opened surface.

## Implementation Direction for Pomodrop

Use Open Island as the visual system, not just inspiration.

Required changes:

- Replace the current rounded-rectangle compact shape with `V6ClosedPillShape`.
- Anchor the island flush to the top edge/notch instead of floating below it.
- Keep the AppKit panel at opened size and animate SwiftUI content inside it.
- Use `#0d0d0f` and `#f1ead9` as the base palette.
- Replace the current `StatusChip` with the custom `UnifiedBars` glyph.
- Remove phase title, timer text, chevron, and progress strip from the closed MacBook state.
- Add a right slot abstraction. For Pomodrop, this can be a short count/state token only if it stays as quiet as Open Island's count badge.
- Make the opened state a top-attached black surface with a header and dense rows/controls, not a small floating card.
- Use icon-only header buttons in `22 x 22` circular controls.
- Keep all text small and monospaced where Open Island does: counts, badges, metrics, command-like values.
- Use full-width scan rows for any expanded state content; avoid nested cards except embedded action/detail bodies.
- Match motion constants exactly unless accessibility reduce-motion is enabled.

Do not carry forward:

- Bottom progress strip in closed state.
- Large timer in closed state.
- Rounded all-corner compact pill.
- Card-like detached expanded panel.
- Colored Pomodoro accent as a dominant surface color.
- Verbose labels in the compact/notch state.

