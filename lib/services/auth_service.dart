// API аккаунта и профиля.

// Основные части:
// - login, register, me, logout и change-password работают с сессией.
// - updateProfile, updateEmail и uploadAvatar меняют данные профиля.
// - deleteAccount удаляет аккаунт; _parseAuth и _parseUser проверяют ответы.

import '../models/user.dart';
import 'api_client.dart';

class AuthService {
  final ApiClient _client;

  AuthService(this._client);

  Future<AuthResult> login(String email, String password) async {
    final data = await _client.post(
      '/auth/login',
      body: {'email': email.trim(), 'password': password},
    );
    return _parseAuth(data);
  }

  Future<AuthResult> register(String email, String password, String name) async {
    final data = await _client.post(
      '/auth/register',
      body: {
        'email': email.trim(),
        'password': password,
        'name': name.trim(),
      },
    );
    return _parseAuth(data);
  }

  Future<User> me() async {
    final data = await _client.get('/auth/me');
    return _parseUser(data);
  }

  Future<void> logout() async {
    try {
      await _client.post('/auth/logout');
    } on ApiException {
      // Токен не хранит состояние на сервере: локальный выход должен работать даже без сети.
    }
  }

  Future<void> changePassword(String oldPassword, String newPassword) async {
    await _client.post(
      '/auth/change-password',
      body: {'old_password': oldPassword, 'new_password': newPassword},
    );
  }

  /// Обновляет только переданные поля.
  Future<User> updateProfile({
    String? name,
    String? bio,
    String? avatar,
    int? dailyGoalMinutes,
    String? accentColor,
    String? themeMode,
  }) async {
    final data = await _client.patch(
      '/auth/profile',
      body: {
        if (name != null) 'name': name.trim(),
        if (bio != null) 'bio': bio.trim(),
        'avatar': ?avatar,
        'daily_goal_minutes': ?dailyGoalMinutes,
        'accent_color': ?accentColor,
        'theme_mode': ?themeMode,
      },
    );
    return _parseUser(data);
  }

  /// Меняет email для входа после проверки текущего пароля на сервере.
  Future<User> updateEmail(String email, String password) async {
    final data = await _client.patch(
      '/auth/email',
      body: {'new_email': email.trim(), 'password': password},
    );
    return _parseUser(data);
  }

  /// Загружает аватар в формате `data:<mime>;base64,...` и возвращает обновлённого пользователя.
  Future<User> uploadAvatar(String dataUrl) async {
    final data = await _client.post(
      '/auth/avatar',
      body: {'avatar': dataUrl},
      timeout: const Duration(seconds: 60),
    );
    return _parseUser(data);
  }

  /// Безвозвратно удаляет аккаунт после проверки пароля.
  Future<void> deleteAccount(String password) async {
    await _client.delete(
      '/auth/account',
      body: {'password': password},
    );
  }

  User _parseUser(dynamic data) {
    if (data is! Map || data['user'] is! Map<String, dynamic>) {
      throw const ApiException('Некорректный ответ сервера');
    }
    return User.fromJson(data['user'] as Map<String, dynamic>);
  }

  AuthResult _parseAuth(dynamic data) {
    if (data is! Map ||
        data['token'] is! String ||
        data['user'] is! Map<String, dynamic>) {
      throw const ApiException('Некорректный ответ сервера');
    }
    return AuthResult(
      user: User.fromJson(data['user'] as Map<String, dynamic>),
      token: data['token'] as String,
    );
  }
}
