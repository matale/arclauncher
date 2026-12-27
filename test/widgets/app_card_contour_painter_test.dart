import 'dart:math';
import 'dart:ui' as ui;

import 'package:arclauncher/widgets/app_card_contour_painter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppCardContourPainter', () {
    test('shouldRepaint returns true when properties differ', () {
      const painter = AppCardContourPainter();

      expect(painter.shouldRepaint(const AppCardContourPainter()), isFalse);
      expect(painter.shouldRepaint(const AppCardContourPainter(alpha: 0.5)), isTrue);
      expect(painter.shouldRepaint(const AppCardContourPainter(radius: 8.0)), isTrue);
      expect(painter.shouldRepaint(const AppCardContourPainter(strokeWidth: 3.0)), isTrue);
    });

    for (final (name, background) in [
      ('white', Colors.white),
      ('black', Colors.black),
      ('grey', Colors.grey),
    ]) {
      test('stands out along every edge of a $name card', () async {
        const width = 200, height = 120;
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder)..drawColor(background, BlendMode.src);
        const AppCardContourPainter(strokeWidth: 2.0).paint(canvas, Size(width.toDouble(), height.toDouble()));
        final image = await recorder.endRecording().toImage(width, height);
        final pixels = (await image.toByteData())!;

        double contrastAt(int x, int y) {
          final offset = (y * width + x) * 4;
          final pixel = Color.fromARGB(
            255,
            pixels.getUint8(offset),
            pixels.getUint8(offset + 1),
            pixels.getUint8(offset + 2),
          );
          return (pixel.computeLuminance() - background.computeLuminance()).abs();
        }

        // Straight parts only, where the outermost pixels belong to the border.
        final edges = {
          'top': [for (var x = 12; x < width - 12; x++) contrastAt(x, 0)],
          'bottom': [for (var x = 12; x < width - 12; x++) contrastAt(x, height - 1)],
          'left': [for (var y = 12; y < height - 12; y++) contrastAt(0, y)],
          'right': [for (var y = 12; y < height - 12; y++) contrastAt(width - 1, y)],
        };
        edges.forEach((edge, contrasts) {
          final visible = contrasts.where((contrast) => contrast > 0.25).length;
          expect(visible / contrasts.length, greaterThan(0.35), reason: edge);
        });
      });
    }

    test('fades between black and white without hard edges', () async {
      const width = 200, height = 120;
      final recorder = ui.PictureRecorder();
      const AppCardContourPainter(strokeWidth: 2.0).paint(Canvas(recorder), const Size(200, 120));
      final image = await recorder.endRecording().toImage(width, height);
      final pixels = (await image.toByteData())!;

      final top = [for (var x = 12; x < width - 12; x++) pixels.getUint8(x * 4)];
      final steps = [for (var i = 1; i < top.length; i++) (top[i] - top[i - 1]).abs()];

      expect(top.reduce(max), greaterThan(240));
      expect(top.reduce(min), lessThan(15));
      expect(steps.reduce(max), lessThan(80));
    });

    testWidgets('handles empty or zero-stroke size gracefully', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: CustomPaint(
                size: Size.zero,
                foregroundPainter: AppCardContourPainter(strokeWidth: 0.0),
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
    });
  });
}
