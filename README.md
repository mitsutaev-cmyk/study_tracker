# Study Tracker

Мобильное приложение для учёта времени учёбы: таймер занятий по предметам,
календарь задач, статистика, мотивация с достижениями, профиль и аккаунт
пользователя, AI-помощник (учебные планы, разбор статистики, проверка работ,
рекомендации, цитаты).

Клиент — Flutter, бэкенд — Node.js + Express + PostgreSQL.

## Возможности

- Регистрация и вход по JWT, восстановление сессии из `SharedPreferences`,
  смена пароля и выход.
- **Аккаунт:** смена email с подтверждением текущего пароля и проверкой
  уникальности; удаление аккаунта с паролем и словом `УДАЛИТЬ` (данные удаляются
  каскадно через `ON DELETE CASCADE`).
- **Профиль:** имя, био, дневная цель, акцентный цвет, тема (системная /
  светлая / тёмная). Аватар — эмодзи или загруженное фото (PNG/JPEG/WebP/GIF,
  до 2 МБ); старый файл на сервере удаляется автоматически.
- Предметы с цветовой меткой; время по каждому предмету.
- Таймер занятия с сохранением на сервере: активное занятие переживает
  перезапуск приложения, его можно завершить или отменить.
- Календарь задач: планирование по дням, отметка выполнения, редактирование
  и удаление.
- Локальные уведомления о незавершённых задачах на 09:00 в день срока
  (Android/iOS) с переключателем в профиле.
- Сборка Windows-приложения (`.exe`) через `build_windows_exe.cmd`.
- Статистика: всего / сегодня / за 7 дней, график по дням, разбивка
  по предметам и AI-разбор.
- Мотивация: серия дней, лучшая серия, дневная цель, уровень и 12 достижений
  с прогрессом.
- Монеты: 1 монета за каждую полную минуту занятия.
- AI-функции: учебный план, анализ статистики, персональные рекомендации,
  проверка работы, мотивационная цитата, подбор ресурсов.

## Текущее состояние

- Код клиента проходит `flutter analyze --fatal-infos --fatal-warnings`
  без замечаний, все тесты проходят, web-сборка успешна.
- Бэкенд запускается, новые ручки аккаунта зарегистрированы и защищены JWT
  (без токена возвращают `401`).
- **PostgreSQL установлен и настроен локально**: версия 16.16, бинарники в
  `C:\Users\Hakurai\pgsql`, данные в `C:\Users\Hakurai\pgdata`, порт `5432`.
  Суперпользователь: `postgres` / пароль `postgres`, база `study_tracker`
  создана, `schema.sql` применён. Автозапуск после перезагрузки настроен
  через папку автозагрузки Windows (`study_tracker_postgres.cmd`).
- **Создан тестовый аккаунт с демо-данными**:
  - Email: `test@example.com`
  - Пароль: `123456`
  На экране входа есть карточка «Тестовый аккаунт» с кнопкой быстрого входа.
- `backend/.env` исключён из git-индекса и находится в `.gitignore`; после
  клонирования репозитория создайте его из `backend/.env.example`.

### Перезапуск бэкенда (Windows PowerShell)

```powershell
# 1. Остановить запущенный сервер в его терминале: Ctrl+C

# 2. Если терминал закрыт, а порт 5000 занят:
Get-NetTCPConnection -LocalPort 5000 -State Listen -ErrorAction SilentlyContinue |
  Select-Object -ExpandProperty OwningProcess |
  ForEach-Object { Stop-Process -Id $_ -Force }

# 3. Запустить заново
cd C:\Users\Hakurai\Desktop\study_tracker\backend
npm run dev     # с автоперезапуском (nodemon)
# или
npm start       # без автоперезапуска
```

Проверка: `http://localhost:5000/api/health` → `{"status":"ok"}`.

## База данных и тестовый аккаунт

### Быстрый способ (без psql)

Нужен запущенный PostgreSQL и настроенный `backend/.env` (см. `.env.example`):

```powershell
cd backend
npm install
npm run db:setup   # создаёт БД study_tracker, применяет schema.sql и создаёт test@example.com / 123456
```

Полезные команды в `backend/`:
- `npm run db:setup` — создать базу (если нет), таблицы, индексы и тестовый аккаунт с демо-данными;
- `npm run db:setup -- --no-demo` — то же самое, но тестовый аккаунт будет пустым (без предметов/задач);
- `npm run db:seed` — повторно создать тестовый аккаунт в существующей базе и сбросить его пароль на `123456`.

Email и пароль тестового аккаунта можно переопределить переменными `TEST_USER_EMAIL` и
`TEST_USER_PASSWORD` в `.env` (по умолчанию `test@example.com` и `123456`).

### Через SQL-файлы (psql, pgAdmin, DBeaver)

Сначала создайте базу `study_tracker` (в psql или SQL-редакторе: `CREATE DATABASE study_tracker;`), затем:

```powershell
psql -U postgres -h localhost -d study_tracker -f backend/schema.sql
psql -U postgres -h localhost -d study_tracker -f backend/seed.sql
```

Оба файла написаны в UTF-8 (`SET client_encoding = 'UTF8';` внутри) и идемпотентны:
повторное выполнение не дублирует таблицы и демо-записи. `seed.sql` содержит
bcrypt-хеш пароля `123456`, поэтому выполняется без Node.js.

### Через Docker (если PostgreSQL не установлен)

```powershell
docker compose up -d
```

Контейнер `postgres:16-alpine` поднимается на порту `5432` с пользователем/паролем
`postgres`/`postgres`, базой `study_tracker` и автоматически выполняет `schema.sql` и `seed.sql`
при первом запуске.

### Автозапуск и ручной старт БД на этом ПК

PostgreSQL установлен портативно в `C:\Users\Hakurai\pgsql` (данные в `C:\Users\Hakurai\pgdata`).
При входе пользователя Windows он стартует автоматически скриптом
`study_tracker_postgres.cmd` из папки автозагрузки (удаление этого файла отключает автозапуск).
Чтобы запустить БД вручную и убедиться, что тестовый аккаунт на месте, выполните в корне проекта:

```powershell
.\start_database.cmd
```

## Структура проекта

Каждый исходный файл начинается с блока комментария `// ...` (Dart) или
`/** ... */` (JavaScript), где описано, что делает файл и его основные части.
Сервисные функции внутри файлов также снабжены пояснениями.

```
lib/
  app.dart                    MaterialApp, тема из accentColor/themeMode, маршруты, splash
  main.dart                   точка входа, инициализация SharedPreferences, DI-провайдеры
  config/api_config.dart      адрес API, --dart-define, resolveAsset для /uploads, таймауты
  models/
    user.dart                 User + AuthResult, парсинг профиля, copyWith
    subject.dart              предмет, toInt для чисел от PostgreSQL
    study_session.dart        занятие, активное состояние, результат завершения
    task.dart                 задача календаря, парсинг даты без времени
    statistics.dart           SubjectStat, DailyStat, сводка Statistics
    motivation.dart           Achievement/Motivation, прогресс и уровень
    study_plan.dart           сохранённый AI-план из JSONB
  providers/
    auth_provider.dart        JWT, профиль, вход/выход, email/аватар/удаление аккаунта
    study_provider.dart       предметы, занятия, статистика, активный таймер
    calendar_provider.dart    задачи, выбранный день и месяц
    motivation_provider.dart  загрузка/сброс мотивационных данных
  services/
    api_client.dart           HTTP-клиент, JWT, JSON, ошибки API, обработка 401
    auth_service.dart         запросы /auth: login/register/profile/email/avatar/delete
    api_service.dart          предметы, занятия, задачи, статистика
    ai_service.dart           вызовы AI-эндпоинтов, разбор JSON
    notification_service.dart локальные напоминания о задачах (flutter_local_notifications)
  screens/
    auth/                     вход и регистрация
    home/                     каркас приложения, drawer, дашборд, аватар
    study/                    список предметов и таймер занятия
    calendar/                 календарь и редактор задач
    stats/                    статистика и график
    motivation/               серия, уровень, достижения
    profile/                  редактирование профиля и управление аккаунтом
    ai/                       планы, рекомендации, цитаты, проверка работ
  utils/
    format.dart               время, даты, hex-цвета
    profile_options.dart      эмодзи/цвета/темы, isImageAvatar, themeModeFromString
  widgets/
    common.dart               загрузка/ошибка/пусто, SectionCard, InlineError
    user_avatar.dart          эмодзи или изображение с fallback
    change_password_dialog.dart диалог смены пароля
    change_email_dialog.dart  диалог смены email с паролем
    delete_account_dialog.dart диалог удаления аккаунта с подтверждением
    ai_result_view.dart       рендер произвольного JSON от AI
backend/
  src/index.js                Express, middleware, /uploads, роуты, 404/ошибки, проверка БД
  src/config/env.js           загрузка .env и проверка JWT_SECRET
  src/config/db.js            pg.Pool, BIGINT/NUMERIC → number
  src/middleware/auth.js      проверка Bearer-токена, req.userId
  src/middleware/validate.js  ошибки express-validator → 400
  src/routes/auth.js          register/login/me/profile/password/email/avatar/delete
  src/routes/subjects.js      CRUD предметов
  src/routes/sessions.js      старт/стоп/отмена занятий, монеты
  src/routes/statistics.js    сводка и график
  src/routes/tasks.js         задачи и отметки выполнения
  src/routes/motivation.js    серия, уровень, достижения
  src/routes/ai.js            AI-эндпоинты и мапинг ошибок OpenAI
  src/services/aiService.js   ленивый OpenAI-клиент и парсинг ответов
  schema.sql                  таблицы и миграции профиля
  seed.sql                    SQL-сид тестового аккаунта и демо-данных
  scripts/setup_database.js   npm run db:setup: создание БД, схемы и тестового аккаунта
  scripts/seed_test_account.js npm run db:seed: создание/сброс тестового аккаунта
docker-compose.yml            запуск PostgreSQL 16 в Docker с авто-миграцией и сидом
build_windows_exe.cmd         сборка Windows-приложения в build/windows/x64/runner/Release
start_database.cmd            запуск локального PostgreSQL и проверка/сид тестового аккаунта
test/
  account_test.dart           типы аватара, URL загрузок, диалоги email/удаления
  models_test.dart            парсинг моделей и copyWith
  utils_test.dart             форматирование, даты, опции профиля
  widget_test.dart            splash, вход, валидация, переход к регистрации
```

## Запуск бэкенда

Требования: Node.js 18+, PostgreSQL 14+ (или Docker).

1. Настройте окружение (на этом ПК `backend/.env` уже настроен):

   ```bash
   cp backend/.env.example backend/.env
   ```

   Укажите `DB_USER`, `DB_PASSWORD`, `DB_HOST`, `DB_NAME`, `DB_PORT`, `JWT_SECRET`
   (длинная случайная строка) и, если нужны AI-функции, `OPENAI_API_KEY`.

2. Инициализируйте базу и тестовый аккаунт:

   ```bash
   cd backend
   npm install
   npm run db:setup
   ```

   Команда сама создаст базу `study_tracker` (если её нет), применит `schema.sql`
   и создаст `test@example.com` / `123456`. Файл `schema.sql` идемпотентен:
   повторный запуск добавит новые таблицы и колонки без потери данных (включая
   `avatar VARCHAR(512)` для путей `/uploads/...`).

3. Запустите сервер:

   ```bash
   npm run dev   # с автоперезапуском (nodemon), или npm start
   ```

   Сервер слушает `0.0.0.0:5000`, health-check: `GET /api/health`.
   Без работающей базы сервер запустится, но вход/регистрация будут возвращать `500`.

## Запуск приложения

Для работы входа, профиля, задач и статистики сначала должен быть запущен бэкенд
(`npm start` в папке `backend`), а PostgreSQL — работать на порту `5432`.

```bash
flutter pub get
flutter run
```

### Запуск как Windows-приложения (`.exe`)

Потребуется Visual Studio Build Tools с компонентами C++ и ATL:

```powershell
.\build_windows_exe.cmd
```

Готовый файл: `build\windows\x64\runner\Release\flutter_app.exe`.
Запускать и копировать на другой ПК нужно вместе со всей папкой `Release`
(рядом с `.exe` лежат DLL и папка `data`), при запущенном бэкенде на `localhost:5000`.

Адрес API выбирается в `lib/config/api_config.dart`:

- Android-эмулятор — `http://10.0.2.2:5000/api`;
- остальные платформы — `http://localhost:5000/api`;
- свой адрес можно передать при запуске:

  ```bash
  flutter run --dart-define=API_URL=http://192.168.1.10:5000/api
  ```

Для реального устройства укажите IP компьютера в локальной сети и убедитесь,
что порт 5000 открыт. HTTP разрешён только для локальной разработки: перед
публикацией переведите бэкенд на HTTPS и уберите `usesCleartextTraffic` из
Android-манифеста. Для iOS добавлено разрешение
`NSPhotoLibraryUsageDescription` (выбор фото для аватара).

## AI

Ключ OpenAI хранится только на сервере (`backend/.env`). Если ключ не задан,
AI-экраны показывают понятное сообщение, остальное приложение работает.
Модель задаётся через `OPENAI_MODEL` (по умолчанию `gpt-4o-mini`), таймаут —
`AI_TIMEOUT_MS`.

## API

| Метод | Путь | Описание |
| --- | --- | --- |
| POST | `/api/auth/register` | Регистрация |
| POST | `/api/auth/login` | Вход |
| GET | `/api/auth/me` | Текущий пользователь |
| POST | `/api/auth/change-password` | Смена пароля |
| PATCH | `/api/auth/profile` | Имя, био, аватар, цель дня, тема, цвет |
| POST | `/api/auth/avatar` | Загрузка фото-аватара (data URL, до 2 МБ) |
| PATCH | `/api/auth/email` | Смена email (нужен текущий пароль) |
| DELETE | `/api/auth/account` | Удаление аккаунта (нужен текущий пароль) |
| GET/POST | `/api/subjects` | Список / создание предмета |
| DELETE | `/api/subjects/:id` | Удаление предмета |
| GET | `/api/sessions` | История занятий |
| GET | `/api/sessions/active` | Активное занятие |
| POST | `/api/sessions/start` | Начать занятие |
| POST | `/api/sessions/end/:id` | Завершить занятие и начислить монеты |
| DELETE | `/api/sessions/:id` | Отменить активное занятие |
| GET | `/api/statistics` | Сводная статистика и график за 7 дней |
| GET | `/api/tasks?from=&to=` | Задачи за период |
| POST | `/api/tasks` | Создать задачу (`title`, `dueDate`, `notes`) |
| PATCH | `/api/tasks/:id` | Изменить задачу или отметить выполненной |
| DELETE | `/api/tasks/:id` | Удалить задачу |
| GET | `/api/motivation` | Серия, уровень, цель дня, достижения |
| POST | `/api/ai/study-plan` | Учебный план |
| GET | `/api/ai/study-plans` | Сохранённые планы |
| GET | `/api/ai/analyze-stats` | Анализ статистики |
| GET | `/api/ai/recommendations` | Персональные рекомендации |
| POST | `/api/ai/review-work` | Проверка работы |
| POST | `/api/ai/motivational-quote` | Мотивационная цитата |
| POST | `/api/ai/resources` | Подбор ресурсов |

Все эндпоинты, кроме `/api/auth/register`, `/api/auth/login` и `/api/health`,
требуют заголовок `Authorization: Bearer <token>`.

Загруженные аватары сохраняются в `backend/uploads/` (папка исключена из git)
и отдаются по `/uploads/<имя файла>`. Поддерживаются PNG, JPEG, WebP и GIF
размером до 2 МБ; перед сохранением проверяются MIME-сигнатура и размер,
при смене аватара старый файл удаляется. Удаление аккаунта удаляет
пользователя и все связанные записи через `ON DELETE CASCADE`.

## Проверка

```bash
flutter analyze --fatal-infos --fatal-warnings
flutter test
flutter build web --release --no-wasm-dry-run
node --check backend/src/index.js
node --check backend/src/routes/auth.js
```

Последние проверки: анализатор чистый, 22 теста пройдены, web-сборка
успешна, синтаксис JS корректный. Тесты не обращаются к сети:
`SharedPreferences` подменяется mock-значениями, проверяются экран входа,
валидация форм, модели и диалоги аккаунта.
