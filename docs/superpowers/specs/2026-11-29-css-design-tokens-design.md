# CSS Design Tokens & Component Variable Architecture

**Date:** 2026-11-29
**Branch:** `simplify-design-system` ([PR #22](https://github.com/spacepolice10/projectile/pull/22)) → merge into `main`

## Goal

Establish a durable, maintainable CSS token architecture for Projectile where `variables.css` defines only shared design-language tokens and each component stylesheet is self-contained, leak-free, and consistent in vocabulary and motion.

## Token Governance Rules

These rules govern both this refactor and future CSS work in `web/app/assets/stylesheets/`:

1. **`variables.css` (`@layer variables`) owns `:root` and `[data-theme]` only** — never component selectors. A token belongs here only if it is:
   - Part of a **coherent design-language scale** (surfaces, ink, accents + paired contrast ink, ring color, status + paired contrast ink, spacing, typography, radii, elevation, borders, opacity, motion),
   - A **cross-component alignment contract** shared by 2+ independent stylesheets (`--control-height`, `--coarse-target`, `--ring`, `--ring-offset`, `--sidebar-inline`, `--background-linen-cloth`, `--surface-gradient`, `--text-shadow-raised`, `--border-pressable`, `--border-color-hovered`), or
   - A **global ordering invariant** (`--z-*` stacking scale).
2. **Never put in `variables.css`**:
   - Literal CSS value aliases (`0`, `100%`, `none`, `1`),
   - Private single-use build-up helpers (e.g. `--linen-cloth-*`),
   - Single-component geometry, variant, or state tokens.
3. **Vocabulary discipline**:
   - Use **`padding`** and **`margin`** (never `pad` or `gutter`).
   - Use **`gap`** / **`gapped`** for layout gap utilities (`--layout-gap`, `[data-gapped]`).
   - Use **`ring`** for focus rings (`--color-ring`, `--ring`, `--ring-offset`).
   - Use **`focused`** (parallel to `hovered` and `active`) for element focus-state variables (`--<component>-focused-*`).
4. **Component-local custom properties**:
   - `--<component>-*` = **public customization hook** (driven by modifiers like `[data-intent]`, `[data-gapped]`, `[data-container-size]` or intentionally overridable by consumers).
   - `--_<component>-*` = **private internal variable** (only declared when referenced 2+ times within the component, e.g. geometry math or concentric radii; always prefixed to prevent DOM inheritance leaks across nested components).
   - **Plain CSS value or direct global token** = default when a value is used once and is not an override hook.
   - **Usage-site fallback chains** (`var(--pressable-hovered-border, var(--pressable-border))`) instead of freezing derived state variables on a base rule.
   - **No cross-file selector coupling**: a stylesheet must never target selectors owned by another component to inject private tokens.

## Global Tokens (`web/app/assets/stylesheets/variables.css`)

Changes relative to `origin/simplify-design-system`:

| Action | Token(s) | Value / Destination |
| --- | --- | --- |
| Add / Restore | `--color-invert-accent-1` | `light-dark(oklch(0.30 0.10 241), oklch(0.32 0.09 241))` — pairs with `--color-accent-1` just like `--color-invert-positive` and `--color-invert-negative`. |
| Rename | `--color-focus` → `--color-ring` | `light-dark(oklch(0.50 0.12 241), oklch(0.82 0.11 241))` |
| Rename | `--outline-focus` → `--ring` | `2px solid var(--color-ring)` |
| Rename | `--outline-offset` → `--ring-offset` | `2px` |
| Add | `--duration-base` | `200ms` — standard overlay/panel/toast motion duration. |
| Inline | `--linen-cloth-canvas`, `--linen-cloth-pattern`, `--linen-cloth-tile-size` | Removed as globals; inlined directly into self-contained `--background-linen-cloth`. |
| Move | `--container-gutter` | Moved to `layout.css` as `--layout-padding: var(--space-h)`. |
| Remove | `--border-transparent` | Replaced locally in `pressable.css` by `var(--border-width) solid transparent`. |
| Remove | `--underline-offset` | Inlined in `base.css` as `text-underline-offset: 0.15em`. |

All remaining scales stay complete in `variables.css`:
- Surfaces (`--color-1..4`), Ink (`--color-invert-1..4`), Accents (`--color-accent-1/2`, `-subtle`, `--color-invert-accent-1`), Ring (`--color-ring`), Status (`--color-positive/negative`, `--color-invert-positive/negative`), Canvas (`--background-linen-cloth`).
- Spacing (`--space-v`, `--space-h`, `-half`, `-2`, `-3`, `-4`, `-5`, `-6`, `-8`).
- Layout (`--container-xs..xl`, `--sidebar-inline`).
- Controls (`--coarse-target`, `--control-height`).
- Borders & Ring (`--border-width`, `--border-color-hovered`, `--border-subtle`, `--border-strong`, `--border-pressable`, `--ring`, `--ring-offset`).
- Elevation & Surfaces (`--shadow-color`, `--shadow-xs..lg`, `--shadow-inset`, `--shadow-overlay`, `--text-shadow-raised`, `--surface-gradient`).
- Radii (`--radius-subtle`, `--radius-base`, `--radius-strong`, `--radius-full`).
- Opacity (`--opacity-quarter`, `--opacity-half`).
- Z-index (`--z-dialog-backdrop`, `--z-dialog`, `--z-dropdown`, `--z-toasts`).
- Typography (`--font-family-sans/mono`, `--line-height-body/heading`, `--font-size-2xl..xs`, `--font-weight-regular/medium/strong`).
- Motion (`--duration-fast`, `--duration-press`, `--duration-base`, `--scale-press`, `--ease-out`, `--ease-in-out`).

## Per-Component & Layer Architecture

### `base.css` (`@layer base`)
- Inline `text-underline-offset: 0.15em`.
- Update `:focus-visible` to `outline: var(--ring); outline-offset: var(--ring-offset);`.

### `checkable.css` (`@layer base`)
- Scope exclusively to checkboxes and radios: `:where(input[type="checkbox"]:not([role="switch"]), input[type="radio"])` and matching labels.
- Public hook: `--checkable-size: 1.25em`.
- Private vars scoped to the element that uses them:
  - `--_checkable-mark-size: calc(var(--checkable-size) * 0.58)` on `input[type="checkbox"]:not([role="switch"])`
  - `--_checkable-dot-size: calc(var(--checkable-size) * 0.42)` on `input[type="radio"]`
- Checked fill and focus ring use `var(--color-ring)`, `var(--ring)`, `var(--ring-offset)`.

### `switchable.css` (`@layer base`, new standalone file)
- Owns `:where(input[type="checkbox"][role="switch"])` and its matching label and coarse-pointer rules — zero dependency on `checkable.css` and zero checkbox property resets.
- Public hook: `--switch-size: 1.25em`.
- Private vars declared in top-down dependency order:
  - `--_switch-inline-size: calc(var(--switch-size) * 2)`
  - `--_switch-padding: calc(var(--switch-size) * 0.11)`
  - `--_switch-thumb-size: calc(var(--switch-size) - var(--_switch-padding) * 2)`
  - `--_switch-travel: calc(var(--_switch-inline-size) - var(--_switch-thumb-size) - var(--_switch-padding) * 2)`
  - `--_switch-spin: 140deg`
  - `--_switch-knob: light-dark(oklch(0.995 0.002 80), oklch(0.96 0.006 82))`
- Track fill inlined on `&::before` (`light-dark(oklch(0.8 0.01 80), oklch(0.16 0.005 82))`).
- Raised bevel computed locally on `&::after` from `var(--_switch-knob)` + `var(--shadow-xs)`.
- Checked track and focus ring use `var(--color-ring)`, `var(--ring)`, `var(--ring-offset)`.

### `pressable.css` (`@layer base`)
- Remove cross-file `--shadow-raised` selector block and `--surface`.
- Public hooks (`--pressable-*`):
  - Base rest: `--pressable-bg`, `--pressable-fg`, `--pressable-border`, `--pressable-gradient`, `--pressable-shadow` (raised bevel computed directly from `var(--pressable-bg)` + `var(--shadow-xs)`).
  - Base state overrides (only where state differs from rest): `--pressable-hovered-bg`, `--pressable-active-bg`, `--pressable-active-gradient`, `--pressable-active-shadow`.
  - Usage-site fallback chains for `:hover:not(:active, :disabled, [aria-disabled="true"])`, `:focus-visible`, and `:active:not(:disabled, [aria-disabled="true"])` using `--pressable-hovered-*`, `--pressable-focused-*`, and `--pressable-active-*` falling back to rest tokens.
- Intents:
  - `[data-intent="primary"]`, `[data-intent="accent"]` (uses `var(--color-invert-accent-1)`), `[data-intent="danger"]`.
  - Rename `[data-intent="ghost"]` → `[data-intent="text"]` (with `[data-intent="text"][data-width="full"]` setting only `--pressable-border: var(--border-width) solid transparent`).
- Update views from `intent: "ghost"` → `intent: "text"`:
  - `web/app/views/shared/_project_sidebar.html.erb`
  - `web/app/views/projects/_form.html.erb`
  - `web/app/views/projects/index.html.erb`

### `uploadable.css` (`@layer base`)
- Rename `--pad`, `--radius`, `--surface` → `--_upload-padding`, `--_upload-radius`, `--_upload-surface`.
- Compute raised bevel locally from `var(--_upload-surface)` + `var(--shadow-xs)`.
- Use `outline: var(--ring); outline-offset: var(--ring-offset);`.

### `inputable.css` (`@layer base`)
- Compute `::file-selector-button` raised bevel locally from `var(--color-2)` + `var(--shadow-xs)`.
- Update focus ring / caret / Lexxy ring references to `var(--color-ring)`, `var(--ring)`, `var(--ring-offset)`.

### `selectable.css` (`@layer base`)
- Update focus ring / border references to `var(--color-ring)`, `var(--ring)`, `var(--ring-offset)`.

### `layout.css` (`@layer layout`)
- Keep `:where([data-layout]) { --layout-gap: initial; }` so nested layouts never inherit parent gaps.
- Replace `--container-gutter` with local public hook `--layout-padding: var(--space-h)` on `:where([data-container-size], [data-layout="breakout"])`.
- Keep `--container-size` public hook; rename `--breakout-content` → `--_breakout-content`.
- Provide zero-global-cost public hooks with local fallbacks:
  - `[data-layout="grid"]`: `minmax(min(100%, var(--grid-min-inline, 14rem)), 1fr)`
  - `[data-layout="auto-grid"]`: `column-width: var(--auto-grid-column-width, 24rem)`

### `form.css` (`@layer components`)
- Rename `--pad-block`, `--pad-inline`, `--radius` → `--_form-padding-block`, `--_form-padding-inline`, `--_form-radius`.
- Rename `--header-face` → `--_form-header-face: var(--color-1)` and inline single-use `--header-edge` and `--header-gradient` expressions directly onto `border-block-end` and `background-image`.

### `project_layout.css` (`@layer components`)
- Rename `--rail-item` → `--_rail-item`.

### `animations.css` (`@layer animations`, new file) + `dialog.css` + `toasts.css`
- Create `web/app/assets/stylesheets/animations.css` in `@layer animations` providing four reusable slide animations with `@media (prefers-reduced-motion: no-preference)` guarding movement while keeping opacity transitions and `animationend` intact:
  - `.sliding-from-bottom` — bottom-to-rest entrance/exit (supports both discrete `<dialog>`/`[popover]` transitions via `@starting-style` + `allow-discrete` and mounted elements via `@keyframes slide-from-bottom`).
  - `.sliding-from-left` — inline-start-to-rest entrance/exit (RTL-aware via `:dir(rtl)`; supports both discrete `<dialog>`/`[popover]` and mounted elements via `@keyframes slide-from-left`).
  - `.sliding-down` — top-to-rest entrance (`@keyframes slide-down`).
  - `.sliding-up` — rest-to-top exit (`@keyframes slide-up`).
- Public hooks on animation classes: `--animation-distance: 0.5rem`, `--animation-duration: var(--duration-base)`.
- `dialog.css`: keeps structural positioning, sizing, surface styling, and `::backdrop` fade (`var(--duration-base)`); removes inline dialog slide rules. `web/app/views/shared/_tabbar.html.erb` adds `sliding-from-bottom` to `<dialog id="tabbar_dialog" class="dialog sliding-from-bottom">`.
- `toasts.css` + `toasts_controller.js`:
  - Replace hardcoded `1px` (+ stale comment) with `var(--border-width)` and `0.2s` with `var(--duration-base)`.
  - Replace `@keyframes toasts--shaking` and `@keyframes toasts--fade-away` with the shared `slide-down` (enter) and `slide-up` (exit after `3s`) keyframes from `animations.css`.
  - Under `prefers-reduced-motion: reduce`, `slide-up` runs as a `1ms linear 3s forwards` opacity fade (zero travel, preserving `animationend`).
  - Update `web/app/javascript/controllers/toasts_controller.js` to remove on `event.animationName == "slide-up"`.

## Verification & Merge Plan

1. Check out `simplify-design-system` (tracking `origin/simplify-design-system`) and apply the refined architecture cleanly.
2. Run a static CSS audit verifying:
   - Every `var(--*)` resolves to an in-scope declaration (zero undefined tokens).
   - Zero component selectors in `variables.css`.
   - Zero unprefixed local custom properties (`--pad*`, `--radius`, `--surface`, etc.) and zero `gutter`/`pad` terminology in custom properties.
   - Zero cross-file selector coupling.
   - Zero leftover `data-intent="ghost"` or `--outline-focus`/`--color-focus` references.
3. Run `bin/rails test` and `bin/rails test:system` from `web/`.
4. Verify rendered behavior against the running local app or headless browser (dialog open/close with `.sliding-from-bottom`, toast slide-down/slide-up dismissal, switch, checkbox, pressables including `text` intent, form card header, upload control).
5. Merge refined `simplify-design-system` into `main` cleanly.
