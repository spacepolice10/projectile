# Projectile icons

Projectile has two icon families. Use the existing monochrome icons for controls, inline actions, and status. Use the full-color project icons for the three labeled project destinations. Do not recolor either family to stand in for the other or use the project artwork to indicate the selected state; the navigation row owns that state.

## Project navigation

| Destination | Approved artwork |
| --- | --- |
| Dashboard | [Blue speedometer](web/app/assets/images/icon-project-dashboard.svg), with a centered dial and a red sector on the right. No digits. |
| Tasks | [Cool white task list](web/app/assets/images/icon-project-tasks.svg), with two equal-height rows: one checked and one open. One edge-to-edge divider separates them. |
| Notes | [Warm white note](web/app/assets/images/icon-project-notes.svg), with a yellow header and one gently wavy line among the three writing strokes. One sheet, not a stack. |

### Construction rules

- **Canvas:** `0 0 20 20`, displayed at 20 CSS px. The front surface is a centered 13 × 13 square at `(3.5, 3.5)`, with a `2.15` corner radius. Keep the clear area around the silhouette; align marks optically within the square.
- **View and depth:** straight on. No outline around the square, shared outer frame, or bevel. Use one vertical surface gradient and a matching silhouette offset `0.5` units downward at `0.1` opacity. The shadow is painted behind the surface, not blurred. Notes uses a hard stop at 25% to distinguish its yellow header from the paper.
- **Marks:** rounded caps for free-standing strokes; flat ends for a rule that touches the edges. Mark weights are approximately `0.65–1.1` units. The `0.38`-unit Tasks divider is deliberately lighter than the row content and bisects the square. Put any color accent where it carries meaning, not on the border.
- **Themes:** use the same artwork in light and dark mode. Judge silhouette, marks, and relative weight at 20 px next to the other two icons on both selected and unselected rows. Enlarged previews are for checking geometry, not choosing detail density.

### SVG and delivery

- One standalone file per destination, in `web/app/assets/images/icon-project-*.svg`. Those files are the source of truth for exact colors and marks; no generated copies or separate theme variants.
- Keep each readable source under 1 KiB. Use basic shapes and paths, at most one gradient, and no filters, masks, embedded images, fonts, animation, or scripts. The order is gradient definition, shadow silhouette, front surface, then marks. No runtime drawing code or SVG build dependency.
- Serve these through the asset pipeline as external `<img>` assets, not as CSS masks or repeated inline SVG. This preserves the artwork's colors and lets the browser reuse the same asset when it appears again. When the row already has a visible label, use empty alt text and explicit `20 × 20` dimensions.
