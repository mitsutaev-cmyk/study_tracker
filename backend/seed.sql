-- Тестовые данные для базы Study Tracker.
-- Запускать ПОСЛЕ schema.sql:
--   psql -U postgres -h localhost -d study_tracker -f backend/seed.sql
--
-- Тестовый аккаунт:
--   Email:  test@example.com
--   Пароль: 123456
--
-- Скрипт идемпотентный: его можно запускать повторно — демо-данные
-- не дублируются, а пароль тестового пользователя сбрасывается на 123456.

SET client_encoding = 'UTF8';

-- Хеш пароля "123456" (bcrypt, 10 раундов).
INSERT INTO users (email, password, name, coins, bio, daily_goal_minutes, accent_color, theme_mode, avatar)
VALUES (
  'test@example.com',
  '$2a$10$zepHVLBn7lSyickhmgHaBOBfncVdyD7uyv9I3tQipfUNbfgLw79D6',
  'Тестовый студент',
  735,
  'Тестовый аккаунт для проверки функций Study Tracker',
  60,
  '#4F46E5',
  'system',
  '🎓'
)
ON CONFLICT (email) DO UPDATE SET
  password = EXCLUDED.password,
  name = EXCLUDED.name,
  bio = EXCLUDED.bio;

-- Предметы (добавляем только те, которых ещё нет у пользователя).
INSERT INTO subjects (user_id, name, color)
SELECT u.id, v.name, v.color
FROM users u
CROSS JOIN (
  VALUES
    ('Математика', '#2196F3'),
    ('Программирование', '#4CAF50'),
    ('Английский язык', '#FF9800')
) AS v(name, color)
WHERE u.email = 'test@example.com'
  AND NOT EXISTS (
    SELECT 1 FROM subjects s WHERE s.user_id = u.id AND s.name = v.name
  );

-- Завершённые занятия за последние 7 дней по 2 сессии в день:
-- 45 минут утром + 60 минут вечером = 105 минут в день.
-- Это даёт серию 7 дней, выполненную дневную цель и несколько достижений.
-- Сессии добавляются только если у пользователя ещё нет ни одного занятия.
INSERT INTO study_sessions (user_id, subject_id, start_time, end_time, duration)
SELECT
  u.id,
  s.id,
  ts.start_time,
  ts.start_time + ts.minutes * INTERVAL '1 minute',
  ts.minutes * 60
FROM users u
CROSS JOIN LATERAL (
  SELECT s.id
  FROM subjects s
  WHERE s.user_id = u.id
  ORDER BY s.id
  LIMIT 1
) s
CROSS JOIN LATERAL generate_series(0, 6) AS days(offset_days)
CROSS JOIN LATERAL (
  VALUES
    (6, 45),
    (3, 60)
) AS slots(hours_ago_extra, minutes)
CROSS JOIN LATERAL (
  SELECT (NOW() - (days.offset_days || ' days')::interval - (slots.hours_ago_extra || ' hours')::interval) AS start_time,
         slots.minutes
) ts
WHERE u.email = 'test@example.com'
  AND NOT EXISTS (SELECT 1 FROM study_sessions ss WHERE ss.user_id = u.id);

-- Задачи календаря на сегодня, завтра и ближайшие дни.
INSERT INTO tasks (user_id, title, notes, due_date, completed, completed_at)
SELECT u.id, v.title, v.notes, CURRENT_DATE + v.day_offset, v.completed,
       CASE WHEN v.completed THEN NOW() - INTERVAL '1 hour' ELSE NULL END
FROM users u
CROSS JOIN (
  VALUES
    ('Повторить формулы по алгебре', 'Линейные и квадратные уравнения', 0, false),
    ('Посмотреть лекцию по Flutter', 'Provider и состояние приложения', 0, true),
    ('Сделать домашнюю работу по английскому', 'Essay на 150 слов', 1, false),
    ('Решить 10 задач по программированию', 'Циклы и массивы', 1, false),
    ('Подготовиться к контрольной', 'Тригонометрия и производные', 3, false),
    ('Прочитать главу учебника', 'Глава 3: основы баз данных', -1, true)
) AS v(title, notes, day_offset, completed)
WHERE u.email = 'test@example.com'
  AND NOT EXISTS (
    SELECT 1 FROM tasks t WHERE t.user_id = u.id AND t.title = v.title
  );
