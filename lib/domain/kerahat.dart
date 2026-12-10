/// Kerahat vakitleri: tek kaynak. Süreler dakika cinsinden.
///
/// Kaynak: Diyanet Din İşleri Yüksek Kurulu fetvası (12.07.2017, "Mekruh vakitler
/// hangileridir..."): doğuştan sonra 40-50 dk, batıştan önce 40-50 dk (orta değer 45),
/// istiva için öğle vaktine yaklaşık 10 dk kala.
const int kerahatSunriseMinutes = 45; // Güneş doğduktan sonra
const int kerahatIstiwaMinutes = 10; // Öğle vaktinden önce
const int kerahatSunsetMinutes = 45; // Akşam vaktinden (batış) önce

const String kerahatSourceUrl =
    'https://kurul.diyanet.gov.tr/tr/fetva/mekruh-vakitler-hangileridir-hangi-vakitlerde-kaza-ve-hangi/0193c42d-52b7-7186-d5b4-f1d3c950ad73';

enum KerahatKind { sunrise, istiwa, sunset }

class KerahatWindow {
  final KerahatKind kind;
  final int start; // gün içi dakika, başlangıç dahil
  final int end; // bitiş hariç

  const KerahatWindow(this.kind, this.start, this.end);

  bool contains(int nowMin) => nowMin >= start && nowMin < end;
}

/// Verilen gün için üç kerahat aralığı (gün içi dakika).
List<KerahatWindow> kerahatWindows({
  required int sunrise,
  required int dhuhr,
  required int maghrib,
}) =>
    [
      KerahatWindow(KerahatKind.sunrise, sunrise, sunrise + kerahatSunriseMinutes),
      KerahatWindow(KerahatKind.istiwa, dhuhr - kerahatIstiwaMinutes, dhuhr),
      KerahatWindow(KerahatKind.sunset, maghrib - kerahatSunsetMinutes, maghrib),
    ];

/// [nowMin] bir kerahat aralığındaysa onu, değilse null döner.
KerahatWindow? activeKerahat(
  int nowMin, {
  required int sunrise,
  required int dhuhr,
  required int maghrib,
}) {
  for (final w in kerahatWindows(sunrise: sunrise, dhuhr: dhuhr, maghrib: maghrib)) {
    if (w.contains(nowMin)) return w;
  }
  return null;
}
