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

/// The number of shades from white to black, both included.
const int _shadeCount = 17;

/// How far each piece of the outline runs into the next one, to hide the joint.
const double _overlap = 0.2;

/// The pieces of the last few outlines drawn, grouped by shade, so that a pulsing
/// highlight does not measure the same path again on every frame.
final Map<(RRect, double), List<Path>> _shadeCache = {};
const int _shadeCacheSize = 8;

/// Strokes [rrect] with stripes that fade from white to black and back.
///
/// Part of the outline always contrasts with what is behind it, so a focused
/// item stays visible whatever its icon or the wallpaper looks like.
/// [stripeLength] is the distance from the whitest to the blackest point. It is
/// approximate: it is adjusted so that a whole number of white and black pairs
/// fits around the outline, without a seam.
void paintStripedRRect(
  Canvas canvas,
  RRect rrect, {
  required double strokeWidth,
  double stripeLength = 16.0,
  double alpha = 1.0,
}) {
  final opacity = alpha.clamp(0.0, 1.0);
  if (rrect.isEmpty || strokeWidth <= 0 || opacity == 0) return;

  final shades = _shadesFor(rrect, stripeLength);
  final paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = strokeWidth;

  for (var shade = 0; shade < _shadeCount; shade++) {
    // Follow a cosine rather than a straight line, to ease in and out of the
    // white and black ends.
    final lightness = (1 + cos(pi * shade / (_shadeCount - 1))) / 2;
    paint.color = Color.from(alpha: opacity, red: lightness, green: lightness, blue: lightness);
    canvas.drawPath(shades[shade], paint);
  }
}

/// Cuts the outline into short pieces and groups them by shade, whitest first.
List<Path> _shadesFor(RRect rrect, double stripeLength) {
  final key = (rrect, stripeLength);
  final cached = _shadeCache[key];
  if (cached != null) return cached;

  final shades = List.generate(_shadeCount, (_) => Path());
  const piecesPerPair = (_shadeCount - 1) * 2;
  for (final metric in (Path()..addRRect(rrect)).computeMetrics()) {
    final pairs = max(1, (metric.length / (stripeLength * 2)).round());
    final pieces = pairs * piecesPerPair;
    final length = metric.length / pieces;
    for (var i = 0; i < pieces; i++) {
      final step = i % piecesPerPair;
      final shade = min(step, piecesPerPair - step);
      shades[shade].addPath(metric.extractPath(i * length, (i + 1) * length + _overlap), Offset.zero);
    }
  }

  if (_shadeCache.length >= _shadeCacheSize) _shadeCache.remove(_shadeCache.keys.first);
  return _shadeCache[key] = shades;
}
