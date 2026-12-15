// Универсальный аватар пользователя.

// Основные части:
// - Для emoji показывает CircleAvatar с текстом.
// - Для /uploads/... или URL грузит изображение и показывает запасной вариант при ошибке.

import 'package:flutter/material.dart';

import '../config/api_config.dart';
import '../utils/profile_options.dart';

/// Показывает emoji-аватар или загруженное изображение;
/// при ошибке загрузки отображается запасной вариант.
class UserAvatar extends StatelessWidget {
  final String avatar;
  final double radius;

  const UserAvatar({
    super.key,
    required this.avatar,
    this.radius = 28,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final emoji = avatar.isEmpty ? '🎓' : avatar;

    if (!isImageAvatar(avatar)) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: scheme.primary,
        child: Text(
          emoji,
          style: TextStyle(fontSize: radius * 0.95),
        ),
      );
    }

    final uri = ApiConfig.resolveAsset(avatar);
    if (uri == null) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: scheme.primary,
        child: const Text('🎓'),
      );
    }

    return CircleAvatar(
      radius: radius,
      backgroundColor: scheme.primaryContainer,
      child: ClipOval(
        child: SizedBox.expand(
          child: Image.network(
            uri.toString(),
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => Center(
              child: Text('🎓', style: TextStyle(fontSize: radius * 0.95)),
            ),
          ),
        ),
      ),
    );
  }
}
