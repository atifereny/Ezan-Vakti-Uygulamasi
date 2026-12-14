class NotificationPrefs {
  static const prayers = ['İmsak', 'Güneş', 'Öğle', 'İkindi', 'Akşam', 'Yatsı'];
  static const kerahatKeys = ['sunrise', 'istiwa', 'sunset'];
  static const selaOptions = [30, 45, 60]; // Cuma selası: öğle vaktinden kaç dk önce

  final Map<String, bool> _enabled;
  final Map<String, bool> _earlyEnabled;
  final Map<String, int>  _earlyMinutes;    // 5-60, 5'er adım
  final Map<String, bool> _kerahatEnabled;
  final bool cumaEnabled;                   // Cuma modu: sela bildirimi + ana ekran şeridi
  final int  selaMinutes;

  NotificationPrefs({
    required Map<String, bool> enabled,
    required Map<String, bool> earlyEnabled,
    required Map<String, int>  earlyMinutes,
    required Map<String, bool> kerahatEnabled,
    this.cumaEnabled = true,
    this.selaMinutes = 45,
  })  : _enabled        = enabled,
        _earlyEnabled   = earlyEnabled,
        _earlyMinutes   = earlyMinutes,
        _kerahatEnabled = kerahatEnabled;

  factory NotificationPrefs.defaults() => NotificationPrefs(
        enabled:        {for (final p in prayers)     p: true},
        earlyEnabled:   {for (final p in prayers)     p: true},
        earlyMinutes:   {for (final p in prayers)     p: 15},
        kerahatEnabled: {for (final k in kerahatKeys) k: true},
      );

  bool isEnabled(String prayer)         => _enabled[prayer]        ?? true;
  bool isEarlyEnabled(String prayer)    => _earlyEnabled[prayer]   ?? true;
  int  earlyMinutesOf(String prayer)    => _earlyMinutes[prayer]   ?? 15;
  bool isKerahatEnabled(String key)     => _kerahatEnabled[key]    ?? true;

  NotificationPrefs _copy({
    Map<String, bool>? enabled,
    Map<String, bool>? earlyEnabled,
    Map<String, int>?  earlyMinutes,
    Map<String, bool>? kerahatEnabled,
    bool? cumaEnabled,
    int?  selaMinutes,
  }) =>
      NotificationPrefs(
        enabled:        enabled        ?? Map.of(_enabled),
        earlyEnabled:   earlyEnabled   ?? Map.of(_earlyEnabled),
        earlyMinutes:   earlyMinutes   ?? Map.of(_earlyMinutes),
        kerahatEnabled: kerahatEnabled ?? Map.of(_kerahatEnabled),
        cumaEnabled:    cumaEnabled    ?? this.cumaEnabled,
        selaMinutes:    selaMinutes    ?? this.selaMinutes,
      );

  NotificationPrefs copyWithEnabled(String prayer, bool v) =>
      _copy(enabled: {..._enabled, prayer: v});

  NotificationPrefs copyWithEarlyEnabled(String prayer, bool v) =>
      _copy(earlyEnabled: {..._earlyEnabled, prayer: v});

  NotificationPrefs copyWithEarlyMinutes(String prayer, int v) =>
      _copy(earlyMinutes: {..._earlyMinutes, prayer: v});

  NotificationPrefs copyWithKerahat(String key, bool v) =>
      _copy(kerahatEnabled: {..._kerahatEnabled, key: v});

  NotificationPrefs copyWithCuma(bool v) => _copy(cumaEnabled: v);

  NotificationPrefs copyWithSelaMinutes(int v) => _copy(selaMinutes: v);
}
