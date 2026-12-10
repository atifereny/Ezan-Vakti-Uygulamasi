import 'package:application/domain/kerahat.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // güneş 07:00, öğle 12:30, akşam 17:00
  const sr = 7 * 60, dh = 12 * 60 + 30, mg = 17 * 60;
  KerahatKind? at(int m) =>
      activeKerahat(m, sunrise: sr, dhuhr: dh, maghrib: mg)?.kind;

  test('güneş doğuşu aralığı', () {
    expect(at(sr - 1), isNull);
    expect(at(sr), KerahatKind.sunrise);
    expect(at(sr + kerahatSunriseMinutes - 1), KerahatKind.sunrise);
    expect(at(sr + kerahatSunriseMinutes), isNull);
  });

  test('istiva ve batış aralığı', () {
    expect(at(dh - kerahatIstiwaMinutes - 1), isNull);
    expect(at(dh - kerahatIstiwaMinutes), KerahatKind.istiwa);
    expect(at(dh), isNull);
    expect(at(mg - kerahatSunsetMinutes), KerahatKind.sunset);
    expect(at(mg), isNull);
  });
}
