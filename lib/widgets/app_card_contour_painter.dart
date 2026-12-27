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

import 'package:arclauncher/widgets/striped_border.dart';
import 'package:flutter/material.dart';

/// Paints the focus border along a card's perimeter, in fading black and white
/// stripes so that it stays visible on any icon or wallpaper.
class AppCardContourPainter extends CustomPainter {
  final double radius;
  final double strokeWidth;
  final double alpha;

  const AppCardContourPainter({
    this.radius = 12.0,
    this.strokeWidth = 1.5,
    this.alpha = 1.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || strokeWidth <= 0) return;

    final halfStroke = strokeWidth / 2.0;
    final rrect = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(halfStroke),
      Radius.circular((radius - halfStroke).clamp(0.0, double.infinity)),
    );

    paintStripedRRect(canvas, rrect, strokeWidth: strokeWidth, alpha: alpha);
  }

  @override
  bool shouldRepaint(covariant AppCardContourPainter oldDelegate) =>
      oldDelegate.radius != radius || oldDelegate.strokeWidth != strokeWidth || oldDelegate.alpha != alpha;
}
