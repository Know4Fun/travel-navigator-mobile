# Travel Navigator Android Design System (`DESIGN.md`)

A warm, editorial **Travel Handbook** design system for the Travel Navigator (AIOS) Flutter Android app. Built in the 9-section `awesome-design-md` format, combining **Claude / Anthropic & Oura** warm paper minimalism, **Airbnb** trip-card scannability, and **Perplexity** lightweight AI progress and provenance surfaces—while preserving the existing 4-screen navigation (`Planning -> Conversation -> Itinerary / Map / AIOS` + `History`).

## 1. Visual Theme & Atmosphere

- **Aesthetic**: Editorial Travel Handbook — calm, tactile, paper-first, and trustworthy. It should feel like opening a thoughtfully typeset linen-bound travel journal assisted by a quiet, transparent AIOS planner.
- **Density**: Comfortable mobile breathing room on 360×800 portrait viewports at 100%–150% system text scale. Never pack walls of gray text; use clear typographic contrast and generous inner card padding (16–20dp) while avoiding bloated dead whitespace.
- **Philosophy**: Trip facts (destination, days, time windows, prices, budget health, unverified notices) must be immediately scannable at a glance; secondary tips, weather prose, and AIOS internals stay cleanly layered and disclosed on demand.

## 2. Color Palette & Roles

| Semantic Role | Hex | Usage |
|---|---|---|
| **Linen Canvas** (`canvas`) | `#FAF9F5` | Primary scaffold background across all screens |
| **Warm Paper** (`surface`) | `#FFFFFF` | Elevated cards, composer container, itinerary activity cards |
| **Oat Surface** (`surfaceMuted`) | `#F2EFE9` | Tonal pill fills, secondary chips, metadata badges, subtle wells |
| **Sand Hairline** (`border`) | `#E5DFD5` | 1px card borders, dividers, subtle input outlines |
| **Forest Primary** (`primary`) | `#1F3B2C` | Primary CTA pills, user chat bubbles, route overview cover, active tab indicator |
| **Pine Accent** (`primarySoft`) | `#E6EFE9` | Active day pill fill, selected chip background, cached-status badge fill |
| **Pine Ink** (`primaryText`) | `#183124` | Text on `primarySoft` pills, price highlights, map action links |
| **Ink Primary** (`ink`) | `#1A221D` | Headings, card titles, primary numeric values |
| **Ink Secondary** (`inkMuted`) | `#5B655F` | Subtitles, timestamps, descriptions, helper text |
| **Amber Notice Bg** (`warningBg`) | `#FEF4E4` | `UnverifiedNotice` badges, map fallback info banner, budget warning well |
| **Amber Notice Ink** (`warningInk`) | `#8A4B08` | Text and icons inside warning/unverified pills |
| **Terracotta Alert** (`danger`) | `#B43C2E` | Destructive delete confirmation, overdraft status, hard error text |
| **Category Accents** | Transport `#2E5A88`, Dining `#B85C28`, Attraction `#1F3B2C`, Stay `#6E4B8A` | Compact category icon badges on itinerary cards and map markers |

## 3. Typography Rules

- **Font Stack**: System Chinese sans (`Noto Sans SC` / `Roboto` on Android) with tabular figures (`FontFeature.tabularFigures()`) for all prices (`¥3,575`), time ranges (`08:00–12:00`), and AIOS durations (`1.2 秒`).
- **Hierarchy**:
  - **Hero Title**: `28sp`, `w700`, height `1.2`, letter-spacing `-0.4` (`这次想去哪儿玩？`).
  - **Screen / Section Title**: `20sp`, `w700`, height `1.25` (`行程安排`, `调度遥测`).
  - **Card Title**: `16sp`, `w700`, height `1.35` (activity names, session titles).
  - **Body Primary**: `14.5sp`, `w400`, height `1.5` (chat messages, itinerary summaries).
  - **Meta / Pill Label**: `12.5sp`, `w600`, height `1.2` (dates, category badges, price chips, status pills).
  - **Eyebrow / Caption**: `12sp`, `w500`, color `inkMuted` (`路线概览`, `灵感快捷入口`).

## 4. Component Stylings

- **Primary CTA Button**: Full-width pill (`radius: 28`), `height >= 52dp`, `#1F3B2C` fill, `#FFFFFF` `w600` text, subtle press state. Used for `开始规划` and the conversation summary card's `查看行程` action.
- **Secondary / Tonal Pills**: `radius: 20`, `#F2EFE9` fill (or `#E6EFE9` when selected), zero heavy drop shadow, 1px hairline border only when unselected on white surfaces.
- **Cards**: `radius: 20` (major hero/composer/cover cards) or `radius: 16` (activity, history, metric cards). White `#FFFFFF` fill, `1px solid #E5DFD5`, plus a whisper-soft warm shadow (`rgba(31, 59, 44, 0.04)`, blur `12`, offset `(0, 4)`).
- **Route Overview Cover**: **Always full-width** (`width: double.infinity`) deep forest `#1F3B2C` card with warm cream typography, destination headline, days + budget progress bar (`¥3,575 / ¥7,500`), and subtle translucent pills.
- **Activity Card**: Compact, scannable layout — top row shows time range + category icon pill + right-aligned tabular price badge (`约 ¥480`); middle shows bold title + 2-line description; bottom action bar keeps `行前提示` compact (no oversized default `ExpansionTile` padding) alongside a clear `地图查看` tonal action.
- **AIOS Metric Grid**: Strict full-width 2-column grid (equal-width cards via `Row` + `Expanded`, never shrink-wrapped `Wrap`), with clear Chinese partition names + translucent Perplexity-style status pills (`已缓存` in Pine Accent, `新生成` in Oat Surface, `空` in muted border).
- **Info / Fallback Banner**: Rounded `14dp` surface in `warningBg` (`#FEF4E4`) with `warningInk` icon and text — never bare floating red text.

## 5. Layout Principles

- **Page Horizontal Padding**: `16dp` standard (`20dp` on hero planning screen).
- **Vertical Rhythm**: `8dp` tight (within a card), `12dp` list item gap, `20dp` section gap.
- **Full-Width Discipline**: Cover cards, summary cards, metric grids, and history items must fill the available content width cleanly; never leave accidental half-width gaps on the right.
- **Sticky / Persistent Controls**: Keep the itinerary day selector pinned above scrolling daily cards; keep the primary planning composer and CTA reachable above the Android IME keyboard.

## 6. Depth & Elevation

- **Flat-First Hierarchy**: Rely primarily on surface contrast (`#FAF9F5` canvas → `#F2EFE9` oat wells → `#FFFFFF` paper cards → `#1F3B2C` forest cover) and `1px #E5DFD5` hairlines.
- **Subtle Warm Shadow**: Use only one micro-elevation (`BoxShadow(color: Color(0x0A1F3B2C), blurRadius: 12, offset: Offset(0, 4))`) on primary interactive cards (composer, route cover, summary card, activity cards). Never stack heavy Material 2 gray shadows.

## 7. Do's and Don'ts

- **Do**: Keep `UnverifiedNotice` pills distinctly tinted in `warningBg`/`warningInk` so human-verification items stand out from neutral metadata (`5 天`, `约 ¥3575`).
- **Do**: Align day-selector chip styling identically across the `行程` and `地图` tabs.
- **Do**: Keep every tappable icon/button at least `48×48dp` with explicit Chinese `Semantics` labels.
- **Don't**: Leave shrink-wrapped hero cards or fixed-width metric tiles that create lopsided empty right margins.
- **Don't**: Use default high-padding `ExpansionTile` dividers inside compact activity cards.
- **Don't**: Render raw red warning text directly on the canvas background without a calm surface container.
- **Don't**: Add bottom navigation bars or break the 4-screen core flow (`Planning -> Conversation -> Detail Tabs` + `History`).

## 8. Responsive Behavior

- **Minimum Target**: `360×800` logical pixels at `150%` system text scale with zero horizontal overflow.
- **Reflow Rules**: Wrap pill rows (`Wrap` with `spacing: 8, runSpacing: 8`), allow multi-line titles on narrow screens, and use `Expanded` / `Flexible` inside card header rows so prices and badges never clip.
- **Keyboard Safety**: Planning and conversation screens keep their composer and submit trigger above `viewInsets.bottom`.

## 9. Agent Prompt Guide & Stage 2 Audit Checklist

When refining Flutter UI in `mobile/lib/`:
- **Colors**: Canvas `#FAF9F5`, Paper `#FFFFFF`, Oat `#F2EFE9`, Border `#E5DFD5`, Forest `#1F3B2C`, Pine Soft `#E6EFE9`, Warning `#FEF4E4` / `#8A4B08`.
- **Audited Gaps Targeted in This Pass**:
  1. `ItineraryScreen`: Fix half-width dark-green Route Overview cover to full-width with budget progress indicator; tighten activity card layout (inline time + category pill + right-aligned price, compact collapsible notes, clean `地图查看` pill).
  2. `ItineraryScreen (Map Tab)`: Unify day chips with Itinerary tab; wrap map tile fallback notice in a calm `warningBg` banner; upgrade selected waypoint card hierarchy.
  3. `ItineraryScreen (AIOS Tab)`: Replace lopsided fixed-width `Wrap` metric tiles with full-width 2-column `Row` cards; replace raw `NEW` icons with clean Chinese labels + Perplexity-style tonal status pills.
  4. `ConversationScreen`: Promote `查看行程` CTA on the summary card to primary forest-green pill (`#1F3B2C`); tint `UnverifiedNotice` badges in warm amber (`#FEF4E4` / `#8A4B08`); refine assistant card & progress step hierarchy.
  5. `PlanningScreen`: Polish composer card elevation, soft oat theme pills, tonal icon badge on filter entry, and balanced vertical rhythm.
  6. `HistoryScreen`: Enrich session cards with destination pill, subtle card elevation, and cleaner metadata hierarchy.
