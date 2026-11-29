# CSS Design Tokens & Component Variable Architecture

**Date:** 2026-11-29

## Goal

Establish a durable, maintainable CSS token architecture for Projectile where `variables.css` defines only shared design-language tokens and each component stylesheet is self-contained, leak-free, and consistent in vocabulary and motion.

## Token Governance Rules

1. **`variables.css` (`@layer variables`) owns `:root` only** — never component selectors or manual theme overrides (system `color-scheme: light dark` drives `light-dark()` automatically). A token belongs here only if it is:
   - Part of a **coherent design-language scale** (surfaces, ink, symmetrical accents/status triads, focus ring, backgrounds, spacing, container sizes, typography, radii, elevation, borders, opacity, motion),
   - A **cross-component alignment contract** (`--control-height`, `--coarse-target`, `--ring`, `--ring-offset`, `--background-linen-cloth`, `--background-surface-gradient`), or
   - A **global ordering invariant** (`--z-*` stacking scale).
2. **Never put in `variables.css`**:
   - Literal CSS value aliases (`0`, `100%`, `none`, `1`) except explicit scale endpoints (`--radius-none`),
   - Private single-use build-up helpers (e.g. `--linen-cloth-*`),
   - Single-component geometry, border, variant, or state tokens (`--border-pressable`, `--border-color-hovered`, `--sidebar-inline`, `--scale-press`).
3. **Vocabulary discipline**:
   - Use **`padding`** and **`margin`** (never `pad` or `gutter`).
   - Use **`gap`** / **`gapped`** for layout gap utilities (`[data-gapped]` setting `gap` directly via `--space-*`).
   - Use **`ring`** for focus rings (`--ring`, `--ring-offset`), kept in its own section separate from palette colors.
   - Use **`focused`** (parallel to `hovered` and `active`) for element focus-state variables (`--<component>-focused-*`).
   - Use **`invert`** consistently for contrasting ink/foreground drawn on top of a matching surface (`--color-invert-1..4`, `--color-invert-accent-1/2`, `--color-invert-positive/negative`).
4. **Component-local custom properties**:
   - `--<component>-*` = **public customization hook**.
   - `--_<component>-*` = **private internal variable** (only when referenced 2+ times within the component; always prefixed to prevent DOM inheritance leaks).
   - **Usage-site fallback chains** (`var(--pressable-hovered-border, var(--pressable-border))`) instead of freezing derived state variables on base rules.

## Global Token Inventory (`web/app/assets/stylesheets/variables.css`)

- **Surfaces**: `--color-1..4`
- **Ink (contrasting foregrounds)**: `--color-invert-1..4`
- **Accents (symmetrical surface / subtle / invert triads)**: `--color-accent-1`, `--color-accent-1-subtle`, `--color-invert-accent-1`, `--color-accent-2`, `--color-accent-2-subtle`, `--color-invert-accent-2`
- **Status (symmetrical surface / subtle / invert triads)**: `--color-positive`, `--color-positive-subtle`, `--color-invert-positive`, `--color-negative`, `--color-negative-subtle`, `--color-invert-negative`
- **Focus ring**: `--ring`, `--ring-offset`
- **Backgrounds**: `--background-linen-cloth`, `--background-surface-gradient`
- **Spacing**: `--space-v`, `--space-h`, `-half`, `-2`, `-3`, `-4`, `-5`, `-6`, `-8`
- **Layout**: `--container-xs`, `--container-sm`, `--container-lg`, `--container-xl`
- **Controls**: `--coarse-target`, `--control-height`
- **Borders**: `--border-subtle`, `--border-strong`
- **Shadows**: `--shadow-sm`, `--shadow-lg` (recessed inset shadows live locally in tactile controls)
- **Radii**: `--radius-none`, `--radius-sm`, `--radius-lg`, `--radius-full`
- **Opacity**: `--opacity-quarter`, `--opacity-half`
- **Z-index**: `--z-dialog-backdrop`, `--z-dialog`, `--z-dropdown`, `--z-toasts`
- **Typography**: `--font-family-sans/mono`, `--line-height-body/heading`, `--font-size-2xs`, `--font-size-xs`, `--font-size-sm`, `--font-size-base-reading`, `--font-size-base-typing` (`max(16px, 1rem)` for inputs/selects to prevent iOS zoom), `--font-size-lg`, `--font-size-xl`, `--font-size-2xl`, `--font-weight-thin/regular/medium/strong`
- **Motion**: `--duration-fast`, `--duration-slow`

## Component & Layer Highlights

- `switchable.css` (`@layer base`): standalone switch control (`--switch-size`, `--_switch-*`), leaving `checkable.css` strictly for checkboxes and radios.
- `pressable.css` (`@layer base`): self-contained raised bevel, local pressable border, usage-site fallback chains (`hovered`/`focused`/`active`), intents `primary`/`secondary`/`accent`/`danger`, radii `none`/`sm`/`lg`/`full`.
- `animations.css` (`@layer animations`): `.sliding-from-bottom`, `.sliding-from-left` (RTL-aware), `.sliding-down`, `.sliding-up` with opt-in motion under `prefers-reduced-motion: no-preference`, used by `dialog.css` / `_tabbar.html.erb` and `toasts.css` / `toasts_controller.js`.
- `layout.css` (`@layer layout`): `[data-gapped]` sets `gap` directly with `--space-*` (non-inherited, keeping `column-gap: 0` on `breakout`); `--layout-padding`, `--container-size` (`xs`/`sm`/`lg`/`xl`/`full`), `--_breakout-content`, and local hooks `--grid-min-inline`, `--auto-grid-column-width`, `--sidebar-inline`.
- `form.css`, `uploadable.css`, `project_layout.css`: prefixed private locals (`--_form-padding-*`, `--_form-radius`, `--_form-header-face`, `--_upload-padding/radius/surface`, `--_rail-item`).
