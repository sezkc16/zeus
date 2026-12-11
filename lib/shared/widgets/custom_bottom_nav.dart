import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:liquid_glass_bottom_nav/liquid_glass_bottom_nav.dart';
import 'package:reicons/reicons.dart';
import 'package:zorox/core/utils/boot_trace.dart';
import 'package:zorox/l10n/generated/app_localizations.dart';

/// The app's bottom navigation, built on the `liquid_glass_bottom_nav`
/// package (0.0.14): a floating frosted-glass pill with a physics sliding
/// bubble, drag-to-switch and haptics.
///
/// The five tabs use the Reicon icon font as plain [IconData] — Filled
/// (`ReiconFilledIcons.home/.puzzle/.library/.grid`), except Search which
/// is Outline (`ReiconIcons.search`, per M M 2026-11-14) — so the exact
/// same icons render on iOS and Android — the font is bundled in the app,
/// no per-platform work, no asset files.
///
/// Build 110 (user 2026-11-21 01:44, 01:49–01:50): the selected tab is
/// a DARK bubble with the theme ACCENT icon and label — build 104's
/// nav-follows-accent, back on the new nav — and the pill is a rounded
/// rectangle (24 pt corners, slightly round, not a full stadium — build
/// 111, user 2026-11-21 04:03 "thoda round corner pe"). The pill wears
/// a thin NEUTRAL rim, no gold rim, no gold glow. The icons, labels,
/// routes and the liquid-glass material itself are exactly as they
/// were — the rim is a Positioned sibling around the package bar inside
/// [_NavPillRim], never inside the package.
/// A Stack is the one wrapper that does not break the +15..+19 rule: the
/// package's root Positioned needs a Stack ancestor, and this Stack is
/// one (a Transform/Padding parent would throw "Incorrect use of
/// ParentDataWidget"). The legacy (non-Impeller) bar is not a floating
/// pill, so it keeps its plain return path.
///
/// The package renders its glass only on Impeller — on by default on iOS,
/// explicitly enabled in AndroidManifest.xml
/// (`io.flutter.embedding.android.EnableImpeller`). Where Impeller is
/// unavailable it falls back to a standard Material bar with the same
/// items. Pass [impellerSupported] false to force that fallback (tests).
///
/// The widget is a [Positioned] overlay: the shell must place it as a
/// direct child of a [Stack] (see [AppScaffold]), not as a Scaffold
/// bottomNavigationBar.
///
/// The package always shows icon + label at its stock settings — the
/// fork was patched in b128 (see packages/liquid_glass_bottom_nav/FORK.md)
/// with `height` / `showLabels` / `bubbleColor`, so the shell can morph
/// the pill into the shrunk icons-only state on scroll down, like
/// AniBee's 0.2.39 nav (user 2026-12-05: "zeus pe vi scroll down karte
/// navigation chota upar pe like anibee ka tarha banado").
class CustomBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final void Function(int) onTap;

  /// Forces the package's legacy Material fallback when false.
  final bool impellerSupported;

  /// b128 scroll-shrink: true while the user is scrolling down —
  /// compact icons-only pill, selected icon in a soft accent bubble.
  /// False is the approved expanded pill (icons + labels, dark bubble).
  final bool shrunk;

  /// The package side margin, animated 16 -> 60 by the shell as the
  /// pill shrinks (the pill narrows and stays centered). Defaults to
  /// the expanded 16.
  final double insets;

  /// The pill height, animated 63 -> 52 by the shell as it shrinks.
  final double pillHeight;

  const CustomBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.impellerSupported = true,
    this.shrunk = false,
    this.insets = _kBottomMargin,
    this.pillHeight = _kPillHeight,
  });

  /// The package insets: the side margin AND the bottom offset the
  /// package adds under the pill. Build 111 (user 2026-11-21 04:07:
  /// "corner k side pe screen dikhe"): 16, the package default, so
  /// the screen shows beside both corners — 8 was nearly
  /// edge-to-edge. The bottom gap itself still comes from
  /// [targetBottomGap] via [navPaddingBottom], not from this value:
  /// the shell feeds padding.bottom = gap − insets, so the pill
  /// still lands 20 pt up.
  static const double _kBottomMargin = 16.0;

  /// The pill's height (package: fixed 63 since build 109).
  static const double _kPillHeight = 63.0;

  /// b128 scroll-shrink: the compact pill height (AniBee's shrunk
  /// pill is 48 from 56; Zeus keeps its 63 -> 52 proportion).
  static const double shrunkPillHeight = 52.0;

  /// b128 scroll-shrink: the compact pill's side margin. At 60 on a
  /// 390 pt phone the pill is 270 wide — five icons-only tabs with
  /// room to breathe, centered. Under 360 pt the package halves it,
  /// as it does for the expanded margin.
  static const double shrunkInsets = 60.0;

  /// b128: the expanded pill's side margin (16, build 111).
  static const double expandedInsets = _kBottomMargin;

  /// b128: the expanded pill's height (63, build 109).
  static const double expandedPillHeight = _kPillHeight;

  /// b128: the animated side margin for a morph position [shrinkT]
  /// (0 = expanded, 1 = shrunk).
  static double insetsForShrink(double shrinkT) =>
      lerpDouble(expandedInsets, shrunkInsets, shrinkT)!;

  /// b128: the animated pill height for a morph position [shrinkT].
  static double heightForShrink(double shrinkT) =>
      lerpDouble(expandedPillHeight, shrunkPillHeight, shrinkT)!;

  /// b128: labels hide and the soft accent bubble appears past the
  /// halfway point of the morph.
  static bool shrunkAt(double shrinkT) => shrinkT > 0.5;

  /// The pill's corner radius (build 111, user 2026-11-21 04:03:
  /// "thoda round corner pe"): 24 pt — slightly round, the curve
  /// clearly visible at both ends, still a rounded rectangle and
  /// not a full stadium (31.5). Build 110's 20 pt read too flat on
  /// the phone. The package paints the selected bubble with this
  /// same radius, so the bubble follows it — one radius keeps pill
  /// and bubble consistent.
  static const double _kPillRadius = 24.0;

  /// How far the pill's bottom edge sits above the physical screen bottom
  /// — the reference app's spot (build 109: 20 pt, was 8). The package
  /// positions the pill at `MediaQuery.padding.bottom + insets`, so the
  /// shell feeds it a bottom padding of [targetBottomGap] −
  /// [_kBottomMargin] (see [navPaddingBottom]).
  static const double targetBottomGap = 20.0;

  /// Breathing room between the pill top and the last content row.
  static const double _kContentBuffer = 12.0;

  /// Total bottom clearance content needs from the physical screen bottom:
  /// pill top (target gap + pill height) + breathing buffer. The shell
  /// reserves this (minus the real safe-area padding, which is already in
  /// the content's MediaQuery) so the last row clears the pill.
  static const double contentClearance =
      targetBottomGap + _kPillHeight + _kContentBuffer;

  /// The `padding.bottom` the package should see so the pill lands at
  /// [targetBottomGap] above the physical screen bottom. The package
  /// positions the pill at `MediaQuery.padding.bottom + insets`, so the
  /// padding must be [targetBottomGap] − [_kBottomMargin] (4): on iOS
  /// (real safe-area padding ~34) that LOWERS it, on Android (real ~0)
  /// it RAISES it — either way the pill lands 20 pt up. Build 109
  /// changed this from lower-only (the old 8 pt gap needed 0, which the
  /// real padding already covered on Android).
  ///
  /// Implemented as a [MediaQuery] override (see [AppScaffold]) — an
  /// [InheritedWidget], not a [RenderObjectWidget] — so the package's root
  /// [Positioned] still talks directly to the shell's [Stack]. A
  /// [Transform] or [Padding] wrapper here would put a render object
  /// between them and throw "Incorrect use of ParentDataWidget" on every
  /// frame — that is exactly what froze the app in +15..+19.
  static double navPaddingBottom(BuildContext context) {
    const needed = targetBottomGap - _kBottomMargin;
    return math.max(0.0, needed);
  }

  /// b128: the `padding.bottom` the shell feeds the package for a
  /// given [insets], so the pill keeps landing at [targetBottomGap]
  /// while the insets animate 16 -> 60 in the shrink morph — the
  /// package positions the pill at `padding.bottom + insets`, so the
  /// padding must fall by exactly as much as the insets rise. It goes
  /// negative when shrunk (20 − 60 = −40); a negative MediaQuery
  /// padding is fine, the package reads it only for its Positioned
  /// bottom (same as [hiddenNavPaddingBottom]).
  static double navPaddingBottomForInsets(double insets) =>
      targetBottomGap - insets;

  /// The `padding.bottom` the shell feeds the package on the Settings
  /// branch so the pill parks entirely below the screen bottom (build
  /// 90). The package positions the pill at
  /// `MediaQuery.padding.bottom + insets` from the bottom edge, so a
  /// NEGATIVE padding sinks the whole 63 px pill below the screen —
  /// invisible and untappable, but still mounted, so its State and
  /// glass layer stay warm and the return to a tab shows it in the
  /// first frame. That is the fix for the pre-87 gap (the pill was
  /// unmounted on Settings and only reappeared ~2 frames into the
  /// 360 ms slide back, his recording 6cc621ab...mp4) without putting
  /// the pill on Settings, which the user rejected in build 87
  /// ("Settings pe chhupa do"). Build 88 parked it ABOVE the screen
  /// top with a screen-tall padding, so it slid up out of view and
  /// down on the return; the user asked (2026-11-19, "upar janese
  /// accha neeche jaye") for the natural bottom-bar direction
  /// instead: sink DOWN below the bottom edge on the way in, rise UP
  /// from below on the way back. The value is exactly
  /// [contentClearance] negated, so the parked pill's top sits
  /// [contentClearance] − insets − pill height = 24 px below the
  /// screen bottom — the same breathing buffer the content keeps
  /// above it. A negative MediaQuery padding is fine: EdgeInsets
  /// carries it, and the package reads padding.bottom only for its
  /// Positioned bottom. An InheritedWidget override like
  /// [navPaddingBottom], so the package's root Positioned still talks
  /// directly to the shell's Stack (the +15..+19 freeze rule).
  static double hiddenNavPaddingBottom(BuildContext context) =>
      -contentClearance;

  /// b131: the parked padding for the pill's CURRENT morph state.
  /// [hiddenNavPaddingBottom] assumed the expanded insets (16): parked
  /// bottom = -95 + 16, top 16 px below the screen. But b128's
  /// scroll-shrink also fired while scrolling Settings itself, growing
  /// insets to 60 — parked bottom rose to -35 and the 52 px pill's top
  /// peeked 17 px into view at the bottom edge (user 2026-12-12:
  /// "setting pe navigation glich", his recording shows the pill's top
  /// edge ghosting under the last rows). Parking must sink by the
  /// current insets + height, so the top stays below the screen in
  /// every morph state.
  static double hiddenNavPaddingBottomFor({
    required double insets,
    required double pillHeight,
  }) => -(insets + pillHeight + 24);

  @override
  Widget build(BuildContext context) {
    // v20+20 diagnostic: boot-trace marker (once per launch).
    BootTrace.markOnce('custombottomnav-build', 'CUSTOMBOTTOMNAV build start');
    final localizations = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    // Light Liquid Glass: the package paints its light-mode pill with a
    // 76% white fill, a 55% white border and full light intensity — a
    // milky, frosted pill (user 2026-11-19, build 83: "white mode pe
    // blurry hein crystal clear karo"). Its dark-mode pill is the clear
    // one (4% fill). The package picks between them from the theme's
    // brightness alone, so on light Liquid Glass it is handed a dark
    // brightness and draws the same clear glass. Colours of the icons and
    // labels are passed in below and do not come from this theme. Theme
    // is not a layout widget: the bar's Positioned still talks to the
    // Stack directly.
    final clearGlass = clearNavGlassFor(theme);
    final bar = LiquidGlassNavBar(
      items: [
        LiquidGlassNavItem(
          id: 'home',
          label: localizations.home,
          icon: ReiconFilledIcons.home,
        ),
        LiquidGlassNavItem(
          id: 'search',
          label: localizations.search,
          // Outline, not Filled — M M asked for the outline search icon
          // (2026-11-14); the other four tabs stay Filled.
          icon: ReiconIcons.search,
        ),
        const LiquidGlassNavItem(
          id: 'plugins',
          // Preview tab name (no l10n key for it): the user approved
          // "Plugins" — the Extensions screen (Zeus Repo + providers).
          label: 'Plugins',
          icon: ReiconFilledIcons.puzzle,
        ),
        LiquidGlassNavItem(
          id: 'library',
          label: localizations.library,
          icon: ReiconFilledIcons.library,
        ),
        const LiquidGlassNavItem(
          id: 'browse',
          // Preview tab name (no l10n key for it): the user asked for a
          // "Browse" tab here in place of the Detail tab (v4) — the world's
          // movies, from TMDB when a key is set, the active provider's home
          // page otherwise.
          label: 'Browse',
          icon: ReiconFilledIcons.grid,
        ),
      ],
      selectedIndex: currentIndex,
      onTap: onTap,
      impellerSupported: impellerSupported,
      // The package insets (build 111: 16 — the side margin, so the
      // screen shows beside the corners). Animated 16 -> 60 by the
      // shell in the b128 shrink morph.
      insets: insets,
      // b128 scroll-shrink: the pill narrows and shortens, labels
      // hide, and the selected icon sits in a soft accent bubble —
      // the AniBee 0.2.39 look. Expanded keeps the approved dark
      // bubble with the accent icon.
      height: pillHeight,
      showLabels: !shrunk,
      bubbleColor: shrunk ? colorScheme.primary.withValues(alpha: 0.22) : null,
      // A rounded rectangle at the 63 pt pill (build 111: 24 pt —
      // slightly round, clearly visible curve, not a stadium).
      borderRadius: _kPillRadius,
      // Build 110 (user 2026-11-21 01:44): the selected tab wears the
      // theme ACCENT again — build 104's nav-follows-accent, back on
      // the new nav (green accent → green icon, gold → gold, blue →
      // blue). The bubble itself stays DARK (the package paints it
      // behind the icon); only the icon + label take the accent.
      // `colorScheme.primary` IS the user's accent (app_theme.dart).
      activeColor: colorScheme.primary,
      inactiveColor: theme.brightness == Brightness.dark
          ? const Color(0xFF9D9A92)
          : colorScheme.onSurfaceVariant,
      iconSize: 24,
      labelStyle: TextStyle(
        fontSize: 9,
        fontWeight: FontWeight.w600,
        // Clear glass over a poster: a soft light halo keeps the dark
        // label readable without tinting the pill.
        shadows: clearGlass
            ? const [Shadow(color: Color(0xCCFFFFFF), blurRadius: 4)]
            : null,
      ),
    );
    if (!clearGlass) {
      return _rimTreatment(bar);
    }
    return _rimTreatment(
      Theme(
        data: theme.copyWith(brightness: Brightness.dark),
        child: bar,
      ),
    );
  }

  /// The thin neutral rim around the floating pill (build 109): the
  /// reference app has no gold rim and no gold glow, so the old
  /// accent-coloured rim + glow are gone. The legacy (non-Impeller) bar
  /// is not a floating pill, so it keeps its plain return path.
  Widget _rimTreatment(Widget bar) {
    if (!impellerSupported) return bar;
    return _NavPillRim(bar: bar, pillHeight: pillHeight, insets: insets);
  }
}

/// The thin neutral rim around the floating dock.
///
/// A separate widget (not inline in [CustomBottomNavBar.build]) so its
/// build reads the tweened [MediaQuery] padding itself: the shell feeds
/// the pill a padding that glides from [CustomBottomNavBar
/// .navPaddingBottom] to [CustomBottomNavBar.hiddenNavPaddingBottom]
/// on the Settings branch, and [CustomBottomNavBar] is passed to the
/// tween as a cached `child` — its own build does not re-run per frame.
/// This widget is a MediaQuery dependent, so it rebuilds on every frame
/// of the glide and the rim sinks with the pill instead of lingering
/// where it was.
///
/// Children, in paint order: the package bar itself (icons, labels,
/// glass — untouched), then the rim (above the glass so it reads on
/// light themes too; 1 px at the pill's exact edge, so it never touches
/// the icons or labels inside). IgnorePointer, so taps still land on
/// the bar.
class _NavPillRim extends StatelessWidget {
  const _NavPillRim({
    required this.bar,
    required this.pillHeight,
    required this.insets,
  });

  final Widget bar;

  /// The pill height this frame (63 expanded, 52 shrunk — the rim
  /// tracks the morph, it is not a fixed 63).
  final double pillHeight;

  /// The pill side margin this frame (16 expanded, 60 shrunk).
  final double insets;

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final paddingBottom = MediaQuery.paddingOf(context).bottom;
    // The package's side margin: insets, or half that under 360 px.
    final horizontalMargin = screenWidth < 360 ? insets / 2 : insets;
    return Positioned.fill(
      child: Stack(
        children: [
          // The package bar itself — icons, labels, glass unchanged.
          bar,
          // Thin neutral rim on the pill's exact outline. White at low
          // alpha: the pill is dark glass in every theme now (light
          // themes get the clear dark glass — see [clearNavGlassFor]),
          // so a white rim reads on all of them. The old accent rim
          // (gold on the default accent) is gone — the reference app
          // has no coloured rim.
          Positioned(
            left: horizontalMargin,
            right: horizontalMargin,
            bottom: paddingBottom + insets,
            height: pillHeight,
            child: IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(
                    CustomBottomNavBar._kPillRadius,
                  ),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.18),
                    width: 1,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Whether the nav pill must be forced onto the package's clear (dark)
/// glass: on every LIGHT theme. Liquid Glass light was the first (build
/// 85); Frost (build 109, user 2026-11-21 00:46: "nav blurry/milky on
/// Frost — pure liquid glass, clear not frosted") is the only other
/// light theme — Arena Gold / Midnight / Obsidian are dark-only — so a
/// plain brightness check covers both without a new theme flag. Dark
/// themes are already clear.
bool clearNavGlassFor(ThemeData theme) => theme.brightness == Brightness.light;

/// Scroll-shrink decision (pure — unit-tested). b128, ported from
/// AniBee's `navShrunkForScroll` (0.2.39, phone-approved): shrink
/// IMMEDIATELY when downward (reverse) scrolling begins — the only
/// threshold is a few px past the top, just enough to ignore
/// bounce/jitter at pixels ~0 — and expand immediately on forward
/// scroll or back near the top. The decision is direction-based, so it
/// cannot flicker mid-scroll.
bool navShrunkForScroll({
  required bool current,
  required ScrollDirection direction,
  required double pixels,
}) {
  if (pixels <= 8) return false;
  if (direction == ScrollDirection.reverse) return true;
  if (direction == ScrollDirection.forward) return false;
  return current;
}
