// Централизованная конфигурация API: адрес, раздача аватаров, таймауты.

// Основные части:
// - baseUrl учитывает --dart-define=API_URL и Android-эмулятор (10.0.2.2).
// - resolveAsset превращает /uploads/... в полный URL; абсолютные URL не трогает.
// - timeout и aiTimeout задают ограничения обычных и AI-запросов.

import 'package:flutter/foundation.dart';

/// Адрес бэкенда.
///
/// Переопределение при сборке/запуске:
///   flutter run --dart-define=API_URL=http://192.168.1.10:5000/api
class ApiConfig {
  ApiConfig._();

  static const String _override = String.fromEnvironment('API_URL');

  static String get baseUrl {
    if (_override.isNotEmpty) return _override;
    // В Android-эмуляторе `localhost` — это сам эмулятор;
    // 10.0.2.2 указывает на хост-машину.
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:5000/api';
    }
    return 'http://localhost:5000/api';
  }

  /// Превращает серверный путь ресурса (`/uploads/...`) в полный URL.
  /// Абсолютные URL и emoji-аватары возвращаются без изменений.
  static Uri? resolveAsset(String? value) {
    if (value == null || value.isEmpty) return null;
    final direct = Uri.tryParse(value);
    if (direct != null && direct.hasScheme) return direct;

    final base = Uri.parse(baseUrl);
    final assetPath = value.startsWith('/') ? value : '/$value';
    return base.replace(path: assetPath, query: null, fragment: null);
  }

  static const Duration timeout = Duration(seconds: 15);

  /// AI-запросы могут занимать гораздо больше времени, чем обычные.
  static const Duration aiTimeout = Duration(seconds: 90);
}
