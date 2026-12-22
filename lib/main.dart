// Точка входа и DI-контейнер приложения.

// Основные части:
// - main инициализирует Flutter и SharedPreferences, затем запускает приложение.
// - AppProviders создаёт ApiClient, сервисы и провайдеры один раз на весь сеанс.
// - initState связывает сервисы и настраивает сброс данных при sign out.
// - dispose закрывает провайдеры и HTTP-клиент.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app.dart';
import 'providers/auth_provider.dart';
import 'providers/calendar_provider.dart';
import 'providers/motivation_provider.dart';
import 'providers/study_provider.dart';
import 'services/ai_service.dart';
import 'services/api_client.dart';
import 'services/api_service.dart';
import 'services/auth_service.dart';
import 'services/notification_service.dart';

const notificationsEnabledKey = 'notifications_enabled';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final notifications = NotificationService();
  await notifications.initialize(
    enabled: prefs.getBool(notificationsEnabledKey) ?? true,
  );
  runApp(
    AppProviders(
      prefs: prefs,
      notifications: notifications,
      child: const StudyTrackerApp(),
    ),
  );
}

/// Связывает сервисы и провайдеры. Сделан виджетом, чтобы widget-тесты могли собрать
/// приложение с подменёнными [SharedPreferences] без обращения к сети.
class AppProviders extends StatefulWidget {
  final SharedPreferences prefs;
  final NotificationService? notifications;
  final Widget child;

  const AppProviders({
    super.key,
    required this.prefs,
    this.notifications,
    required this.child,
  });

  @override
  State<AppProviders> createState() => _AppProvidersState();
}

class _AppProvidersState extends State<AppProviders> {
  late final ApiClient _apiClient;
  late final AuthService _authService;
  late final ApiService _apiService;
  late final AIService _aiService;
  late final AuthProvider _authProvider;
  late final StudyProvider _studyProvider;
  late final CalendarProvider _calendarProvider;
  late final MotivationProvider _motivationProvider;

  @override
  void initState() {
    super.initState();
    _apiClient = ApiClient();
    _authService = AuthService(_apiClient);
    _apiService = ApiService(_apiClient);
    _aiService = AIService(_apiClient);
    _authProvider = AuthProvider(_authService, widget.prefs, _apiClient);
    _studyProvider = StudyProvider(_apiService);
    _calendarProvider = CalendarProvider(
      _apiService,
      notifications: widget.notifications,
    );
    _motivationProvider = MotivationProvider(_apiService);
    _authProvider.onSignedOut = () {
      _studyProvider.reset();
      _calendarProvider.reset();
      _motivationProvider.reset();
    };
  }

  @override
  void dispose() {
    _studyProvider.dispose();
    _calendarProvider.dispose();
    _motivationProvider.dispose();
    _authProvider.dispose();
    _apiClient.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: _apiClient),
        Provider<AuthService>.value(value: _authService),
        Provider<ApiService>.value(value: _apiService),
        Provider<AIService>.value(value: _aiService),
        ChangeNotifierProvider<AuthProvider>.value(value: _authProvider),
        ChangeNotifierProvider<StudyProvider>.value(value: _studyProvider),
        ChangeNotifierProvider<CalendarProvider>.value(value: _calendarProvider),
        ChangeNotifierProvider<MotivationProvider>.value(
          value: _motivationProvider,
        ),
        Provider<NotificationService?>.value(value: widget.notifications),
        Provider<SharedPreferences>.value(value: widget.prefs),
      ],
      child: widget.child,
    );
  }
}
