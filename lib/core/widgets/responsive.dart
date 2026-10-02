import 'package:flutter/material.dart';

/// Width in logical pixels at which screens switch to two-pane layouts.
///
/// Matches Material 3's "expanded" window size class (840dp+). Tablets in
/// landscape and large foldables land here; phones and portrait tablets
/// stay single-pane.
const double kTwoPaneBreakpointDp = 840;

/// Whether the current window is wide enough for a two-pane layout.
///
/// Reads [MediaQuery.sizeOf] inside `build`, so folding/unfolding a
/// foldable (or rotating the device) re-evaluates the breakpoint and the
/// layout switches without any hardcoded sizes or manual listeners.
bool isTwoPane(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= kTwoPaneBreakpointDp;

/// Whether the device is in landscape orientation.
///
/// Chart cards use this to stretch into the wider space (taller aspect
/// ratio, horizontal legend placement). Like [isTwoPane] it reads
/// [MediaQuery] in `build`, so orientation changes re-layout through the
/// normal rebuild — provider-held chart state (period/currency/budget
/// selection) is untouched by the rebuild.
bool isLandscape(BuildContext context) =>
    MediaQuery.orientationOf(context) == Orientation.landscape;
