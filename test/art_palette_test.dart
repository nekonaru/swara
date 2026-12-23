import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:swara/services/art_palette_service.dart';

// Real decode and colour math: the ambient player wash must pick a colour
// that matches the cover, and must refuse grey or black art instead of
// tinting the screen with mud.
void main() {
  Uint8List solid(int r, int g, int b) {
    final image = img.Image(width: 32, height: 32);
    img.fill(image, color: img.ColorRgb8(r, g, b));
    return Uint8List.fromList(img.encodePng(image));
  }

  test('a vivid cover yields a colour of its own hue', () {
    final argb = ArtPaletteService.debugDominantArgb(solid(220, 40, 40));
    expect(argb, isNotNull);
    final color = Color(argb!);
    expect(color.r, greaterThan(color.g));
    expect(color.r, greaterThan(color.b));
  });

  test('a grey cover yields no colour so the accent is kept', () {
    expect(ArtPaletteService.debugDominantArgb(solid(128, 128, 128)), isNull);
  });

  test('a black cover yields no colour', () {
    expect(ArtPaletteService.debugDominantArgb(solid(0, 0, 0)), isNull);
  });

  test('undecodable bytes return null instead of throwing', () {
    expect(
        ArtPaletteService.debugDominantArgb(Uint8List.fromList([1, 2, 3])),
        isNull);
  });
}
