// Тесты аккаунта и профиля.

// Основные части:
// - Проверяют типы аватара и разрешение /uploads/... в полный URL.
// - Widget-тесты проверяют валидацию диалогов email и удаления аккаунта.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_app/config/api_config.dart';
import 'package:flutter_app/models/user.dart';
import 'package:flutter_app/utils/profile_options.dart';
import 'package:flutter_app/widgets/change_email_dialog.dart';
import 'package:flutter_app/widgets/delete_account_dialog.dart';

void main() {
  group('account helpers', () {
    test('detects image avatars', () {
      expect(isImageAvatar('🎓'), isFalse);
      expect(isImageAvatar('/uploads/avatar.png'), isTrue);
      expect(isImageAvatar('https://example.com/a.jpg'), isTrue);
      expect(isImageAvatar(null), isFalse);
    });

    test('resolves uploaded avatar paths against the API origin', () {
      final uri = ApiConfig.resolveAsset('/uploads/avatar-1.png');

      expect(uri, isNotNull);
      expect(uri!.scheme, 'http');
      expect(uri.path, '/uploads/avatar-1.png');
      expect(uri.path, isNot(contains('/api')));
    });

    test('keeps absolute avatar URLs', () {
      final uri = ApiConfig.resolveAsset('https://cdn.example.com/a.png');

      expect(uri.toString(), 'https://cdn.example.com/a.png');
    });

    test('user keeps an uploaded avatar value', () {
      final user = User.fromJson({
        'id': 1,
        'email': 'a@b.c',
        'name': 'Ann',
        'coins': 0,
        'avatar': '/uploads/avatar-1.png',
      });

      expect(isImageAvatar(user.avatar), isTrue);
      expect(user.copyWith(avatar: '🚀').avatar, '🚀');
    });
  });

  testWidgets('email dialog rejects the current address', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ChangeEmailDialog(currentEmail: 'me@example.com'),
        ),
      ),
    );

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'me@example.com');
    await tester.enterText(fields.at(1), 'password');
    await tester.tap(find.text('Изменить'));
    await tester.pump();

    expect(find.text('Этот email уже текущий'), findsOneWidget);
  });

  testWidgets('delete dialog requires the confirmation word', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: DeleteAccountDialog()),
      ),
    );

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'password');
    await tester.enterText(fields.at(1), 'нет');
    await tester.tap(find.text('Удалить навсегда'));
    await tester.pump();

    expect(find.text('Введите УДАЛИТЬ'), findsOneWidget);
  });
}
