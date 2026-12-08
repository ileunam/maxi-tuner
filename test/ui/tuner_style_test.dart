import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maxi_tuner/ui/tuner_style.dart';

void main() {
  test('usa la paleta crema', () {
    expect(TunerColors.background, const Color(0xFFF4ECDF));
    expect(TunerColors.ink, const Color(0xFF3B2A1F));
    expect(TunerColors.onInk, const Color(0xFFFFFFFF));
    expect(TunerColors.needle, const Color(0xFFC2452D));
    expect(TunerColors.zone, const Color(0xFFE3D4BE));
    expect(TunerColors.zoneInTune, const Color(0xFF2F8A56));
    expect(TunerColors.fur, const Color(0xFFF7F3EC));
  });

  test('Fredoka en SemiBold y Regular', () {
    expect(fredoka(20).fontFamily, 'Fredoka');
    expect(fredoka(20).fontWeight, FontWeight.w400);
    expect(fredoka(20, bold: true).fontWeight, FontWeight.w600);
  });
}
