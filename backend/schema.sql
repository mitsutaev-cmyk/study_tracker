-- Схема базы данных Study Tracker (PostgreSQL 14+).
-- Перед применением создайте базу: CREATE DATABASE study_tracker;
-- Применение из терминала: psql -U postgres -h localhost -d study_tracker -f backend/schema.sql
-- Или автоматически без psql: cd backend && npm run db:setup

-- Гарантируем чтение русских строк в UTF-8 при запуске psql на Windows.
SET client_encoding = 'UTF8';

CREATE TABLE IF NOT EXISTS users (
  id          SERIAL PRIMARY KEY,
  email       VARCHAR(255) NOT NULL UNIQUE,
  password    VARCHAR(255) NOT NULL,
  name        VARCHAR(255),
  coins       INTEGER NOT NULL DEFAULT 0,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Настройки профиля. Отдельные операторы делают файл идемпотентным для
-- баз, созданных до появления этих колонок.
ALTER TABLE users ADD COLUMN IF NOT EXISTS avatar VARCHAR(16) NOT NULL DEFAULT '🎓';
ALTER TABLE users ADD COLUMN IF NOT EXISTS bio VARCHAR(500) NOT NULL DEFAULT '';
ALTER TABLE users ADD COLUMN IF NOT EXISTS daily_goal_minutes INTEGER NOT NULL DEFAULT 60;
ALTER TABLE users ADD COLUMN IF NOT EXISTS accent_color VARCHAR(7) NOT NULL DEFAULT '#4F46E5';
ALTER TABLE users ADD COLUMN IF NOT EXISTS theme_mode VARCHAR(10) NOT NULL DEFAULT 'system';

-- Загруженные аватары хранятся как пути /uploads/<file> вместо короткого эмодзи.
ALTER TABLE users ALTER COLUMN avatar TYPE VARCHAR(512);

CREATE TABLE IF NOT EXISTS subjects (
  id          SERIAL PRIMARY KEY,
  user_id     INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  name        VARCHAR(255) NOT NULL,
  color       VARCHAR(16) NOT NULL DEFAULT '#2196F3',
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS study_sessions (
  id          SERIAL PRIMARY KEY,
  user_id     INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  subject_id  INTEGER NOT NULL REFERENCES subjects(id) ON DELETE CASCADE,
  start_time  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  end_time    TIMESTAMPTZ,
  duration    INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE IF NOT EXISTS study_plans (
  id          SERIAL PRIMARY KEY,
  user_id     INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  subject     VARCHAR(255) NOT NULL,
  goal        TEXT NOT NULL,
  plan_data   JSONB NOT NULL,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS work_reviews (
  id          SERIAL PRIMARY KEY,
  user_id     INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  subject     VARCHAR(255) NOT NULL,
  work_type   VARCHAR(64),
  review_data JSONB NOT NULL,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Планировщик: что пользователь хочет сделать и к какому дню.
CREATE TABLE IF NOT EXISTS tasks (
  id           SERIAL PRIMARY KEY,
  user_id      INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  title        VARCHAR(255) NOT NULL,
  notes        VARCHAR(1000) NOT NULL DEFAULT '',
  due_date     DATE NOT NULL,
  completed    BOOLEAN NOT NULL DEFAULT FALSE,
  completed_at TIMESTAMPTZ,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_subjects_user ON subjects(user_id);
CREATE INDEX IF NOT EXISTS idx_sessions_user ON study_sessions(user_id);
CREATE INDEX IF NOT EXISTS idx_sessions_subject ON study_sessions(subject_id);
CREATE INDEX IF NOT EXISTS idx_tasks_user_date ON tasks(user_id, due_date);

-- У пользователя может быть только одно активное занятие одновременно.
CREATE UNIQUE INDEX IF NOT EXISTS idx_sessions_one_active
  ON study_sessions(user_id) WHERE end_time IS NULL;
