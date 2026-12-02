# Mobile visual assets

The family-worship reference and dove were supplied by the user on 2 December 2026.

- Family photograph: `mobile/assets/images/family-worship.png`. The supplied image is
  preserved; Flutter applies the theme tint, crop and fade when displaying it.
- Dove: `mobile/assets/images/peace-dove.png`. Prepared from the supplied reference
  using the built-in image generation tool in background-extraction mode with transparent
  background enabled. It replaces the previous painted dove. The brief arrival animation
  continues to respect the device's reduced-motion setting.

Exact image-edit prompt:

> Use case: background-extraction. Edit target: the attached white dove holding an olive branch on a flat gray background. Asset type: app decorative dove. Remove only the flat gray background and empty margins. Preserve the exact dove, feather detail, pose, eye, feet, beak and green olive branch from the supplied image. Output the full dove and branch centered in a tightly framed square image with real transparent alpha background, with a small transparent margin so no feather is clipped. Do not redraw, restyle, add shadows, text, or any other object.

No Scripture or lesson wording was changed. The supplied photograph's original authorship
and licence have not been independently established.

## Verse sharing backgrounds

Three original portrait backgrounds were generated using the built-in image generation
tool on 2 December 2026. They contain no embedded text; the app places the exact selected
verse, reference and edition on top. The same art supports square and story crops.

- `mobile/assets/images/verse-sunrise.png`: peaceful sunrise above layered Rwanda hills,
  a pale peach sky and misty valleys, with quiet open space for the verse.
- `mobile/assets/images/verse-lake.png`: an East African lake at blue hour, indigo and plum
  tones, distant low mountains and a soft golden horizon.
- `mobile/assets/images/verse-leaves.png`: warm ivory paper with muted sage olive leaves
  around the corners and a clear central area.

The generation briefs requested photorealistic natural scenery for the first two and
a subtle botanical paper background for the third, all in portrait 9:16, with generous
negative space and no lettering, logos or watermarks.
