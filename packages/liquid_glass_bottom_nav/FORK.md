# liquid_glass_bottom_nav fork (Zeus)

Fork of `liquid_glass_bottom_nav` 0.0.14 (pub.dev), vendored under
`packages/liquid_glass_bottom_nav` and wired through `dependency_overrides`
in the app's `pubspec.yaml`. Everything is byte-identical to 0.0.14 except
the one change below.

## The change — guard the OpenGL ES Y-flips for engine >= 3.44

On some Android phones Impeller falls back to OpenGL ES (no Vulkan). On
those phones the nav pill rendered a vertically-mirrored copy of the screen
content inside itself ("Zeus" mirrored as "Σoιιe", the bolt smeared like a
flame, search/settings icons mirrored as a stray "8") — on every screen, and
only on those phones. iPhone (Metal) and Vulkan Android phones never showed
it.

Root cause: Flutter's OpenGLES coordinate-system unification (engine after
3.44.0, in stable 3.47) made render-to-texture content top-down on every
backend, which turned the shaders' manual Y-flips under
`IMPELLER_TARGET_OPENGLES` into a double flip. The sibling package
`liquid_glass_easy` fixed the identical bug the same way (changelog 4.3.4),
and Flutter's own breaking-change doc
("OpenGL ES render-to-texture content is stored top-down") prescribes this
guard.

All six `IMPELLER_TARGET_OPENGLES` Y-flip sites are now guarded with
`#if defined(IMPELLER_TARGET_OPENGLES) &&
!defined(IMPELLER_OPENGLES_UNFLIPPED_DEPRECATED)`, so the flip still runs
on engines < 3.44 that need it and is skipped on engines >= 3.44 where the
engine defines the macro:

- `liquid_glass_final_render.frag` — `screenUV` flip and `geometryUV` flip
  (the render path the nav bar actually uses: `LiquidGlassLayer` /
  `LiquidGlassFilter` load this shader; the geometry texture comes from
  `liquid_glass_geometry_blended.frag`)
- `liquid_glass_filter.frag` — `screenUV` flip
- `liquid_glass_geometry_blended.frag` — `screenUV` flip (dead code there,
  guarded for consistency)
- `shared.glsl` / `render.glsl` — `computeY()` flip (used by
  `liquid_glass_arbitrary.frag`)

The `transformedCoord` reassignment under `#ifdef
IMPELLER_TARGET_OPENGLES` in `liquid_glass_arbitrary.frag` is left alone:
once `computeY()` stops flipping, it is a no-op on new engines and it
preserves the old behaviour on old engines.

No Dart code changed. No look change: on Vulkan/Metal the guarded code is
not compiled at all, and on new-engine GLES the pill now samples the
backdrop the right way up. The pill stays clear liquid-glass (no blur/tint
added).

## Updating

To rebase onto a newer liquid_glass_bottom_nav: copy the new version over
this directory, re-apply the six guards above (search for
`IMPELLER_TARGET_OPENGLES` in `lib/src/liquid_glass_renderer/assets/shaders/`),
and keep this note current. If upstream ever ships the guard itself, this
fork can be dropped.

## b128 — scroll-shrink nav (Zeus 2.1.18, user 2026-12-05: "zeus pe vi
scroll down karte navigation chota upar pe like anibee ka tarha banado")

Ported from AniBee's 0.2.38 package patch (same fork, proven on the phone
there). `LiquidGlassNavBar` gains three optional parameters, all defaulting
to stock behaviour so existing callers are unchanged:

- `height` (default 63.0): bar height, was hardcoded 63 in two `SizedBox`
  sites. The shrink morph animates 63 -> 52; the resting bubble keeps its
  5 px inset (`height - 10`, top 5.0) and the held bubble still overlaps
  by 6 px (`height + 12`, top -6.0) — at 63 these are exactly the old
  53/5.0 and 75/-6.0 values.
- `showLabels` (default true): hides the tab labels (icons only) in the
  shrunk state, in both the Impeller pill and the `_LegacyNavBar`.
- `bubbleColor` (default null): resting-bubble color override; the shrunk
  nav passes a soft accent tint, otherwise the stock dark/light bubble.

`_LegacyNavBar` always takes insets 16.0 now (it is a full-width bar, not
a floating pill — its padding derives from insets as AppSpacing, so the
animated pill insets 16 -> 60 would blow it up). No look change at the
stock defaults.
