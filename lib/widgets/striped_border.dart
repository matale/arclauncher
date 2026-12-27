/*
 * FLauncher
 * Copyright (C) 2021  Étienne Fesser
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <https://www.gnu.org/licenses/>.
 */

import 'dart:math';
import 'dart:ui';

const Color _lightStripe = Color(0xFFFFFFFF);
const Color _darkStripe = Color(0xFF000000);

/// The stripes of the last few outlines drawn, so that a pulsing highlight does
/// not measure the same path again on every frame.
final Map<(RRect, double), (Path, Path)> _stripeCache = {};
const int _stripeCacheSize = 8;

/// Strokes [rrect] with alternating black and white stripes.
///
/// One of the two colors always contrasts with what is behind the outline, so a
/// focused item stays visible whatever its icon or the wallpaper looks like.
/// [stripeLength] is approximate: it is adjusted so that a whole number of
/// black and white pairs fits around the outline, without a seam.
void paintStripedRRect(
  Canvas canvas,
  RRect rrect, {
  required double strokeWidth,
  double stripeLength = 8.0,
  double alpha = 1.0,
}) {
  final opacity = alpha.clamp(0.0, 1.0);
  if (rrect.isEmpty || strokeWidth <= 0 || opacity == 0) return;

  final (lightStripes, darkStripes) = _stripesFor(rrect, stripeLength);
  final paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = strokeWidth;

  canvas.drawPath(darkStripes, paint..color = _darkStripe.withValues(alpha: opacity));
  canvas.drawPath(lightStripes, paint..color = _lightStripe.withValues(alpha: opacity));
}

(Path, Path) _stripesFor(RRect rrect, double stripeLength) {
  final key = (rrect, stripeLength);
  final cached = _stripeCache[key];
  if (cached != null) return cached;

  final light = Path();
  final dark = Path();
  for (final metric in (Path()..addRRect(rrect)).computeMetrics()) {
    final pairs = max(1, (metric.length / (stripeLength * 2)).round());
    final length = metric.length / (pairs * 2);
    for (var i = 0; i < pairs * 2; i++) {
      (i.isEven ? light : dark).addPath(metric.extractPath(i * length, (i + 1) * length), Offset.zero);
    }
  }

  if (_stripeCache.length >= _stripeCacheSize) _stripeCache.remove(_stripeCache.keys.first);
  return _stripeCache[key] = (light, dark);
}
