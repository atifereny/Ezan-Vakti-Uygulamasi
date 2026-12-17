import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'update_service.dart';

/// Güncelleme APK'sını uygulama içinde indirir ve Android kurulum ekranını açar.
class UpdateInstaller {
  static const _channel = MethodChannel('com.example.application/updater');

  /// "Bilinmeyen kaynaklardan uygulama yükle" izni bu uygulamaya verilmiş mi.
  static Future<bool> canInstall() async =>
      (await _channel.invokeMethod<bool>('canInstall')) ?? false;

  /// Android'in bu uygulama için izin ayarı ekranını açar.
  static Future<void> openInstallSettings() => _channel.invokeMethod('openInstallSettings');

  /// APK'yı indirir ([onProgress] 0..1), boyut ve özeti doğrular, kurulumu başlatır.
  /// Hata olursa [UpdateInstallException] fırlatır; çağıran tarayıcıya düşebilir.
  static Future<void> downloadAndInstall(
    UpdateInfo info, {
    required void Function(double) onProgress,
  }) async {
    final url = info.apkUrl;
    if (url == null) throw UpdateInstallException('Sürümde APK dosyası yok.');

    // Klasörü yerel taraf verir (cache/updates); FileProvider yolu ile aynıdır. Directory.systemTemp
    // Android'de her zaman bu klasör olmayabilir ve FileProvider dosyayı bulamazdı.
    final dir = await _channel.invokeMethod<String>('downloadDir');
    if (dir == null) throw UpdateInstallException('İndirme klasörü hazırlanamadı.');
    final file = File('$dir/ezan-vakti-${info.version}.apk');
    final client = http.Client();
    try {
      final res = await client.send(http.Request('GET', Uri.parse(url)))
          .timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) {
        throw UpdateInstallException('İndirme hatası (${res.statusCode}).');
      }
      final total = res.contentLength ?? info.apkSize ?? 0;
      var got = 0;
      final sink = file.openWrite();
      try {
        await for (final chunk in res.stream.timeout(const Duration(seconds: 30))) {
          sink.add(chunk);
          got += chunk.length;
          if (total > 0) onProgress(got / total);
        }
      } finally {
        await sink.close();
      }

      if (info.apkSize != null && got != info.apkSize) {
        throw UpdateInstallException('İndirilen dosya eksik, tekrar deneyin.');
      }
      final want = info.apkSha256;
      if (want != null && (await sha256.bind(file.openRead()).first).toString() != want) {
        throw UpdateInstallException('İndirilen dosya doğrulanamadı.');
      }
    } on UpdateInstallException {
      await _delete(file);
      rethrow;
    } catch (e) {
      await _delete(file);
      throw UpdateInstallException('İndirilemedi: bağlantınızı kontrol edin.');
    } finally {
      client.close();
    }

    onProgress(1);
    try {
      await _channel.invokeMethod('install', file.path);
    } on PlatformException catch (e) {
      throw UpdateInstallException('Kurulum başlatılamadı: ${e.message}');
    }
  }

  static Future<void> _delete(File f) async {
    try {
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }
}

class UpdateInstallException implements Exception {
  final String message;
  UpdateInstallException(this.message);
  @override
  String toString() => message;
}
