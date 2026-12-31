/**
 * Полная инициализация SQL-базы Study Tracker без использования psql CLI.
 *
 * Что делает:
 * 1. Подключается к служебной базе `postgres` (данные подключения берёт из backend/.env).
 * 2. Создаёт базу DB_NAME (по умолчанию `study_tracker`), если её ещё нет.
 * 3. Применяет `backend/schema.sql` (создание таблиц, колонок и индексов).
 * 4. Создаёт тестовый аккаунт test@example.com / 123456 с демо-данными.
 *
 * Запуск: cd backend && npm run db:setup
 * Флаг --no-demo создаёт тестовый аккаунт без демо-данных.
 */

const fs = require('fs');
const path = require('path');
const { Client } = require('pg');
const env = require('../src/config/env');
const { seedTestAccount, TEST_EMAIL, TEST_PASSWORD } = require('./seed_test_account');

const dbName = env.DB_NAME || 'study_tracker';

async function main() {
  if (!/^[A-Za-z_][A-Za-z0-9_]*$/.test(dbName)) {
    throw new Error(`Недопустимое имя базы данных: "${dbName}"`);
  }

  const connectionConfig = {
    user: env.DB_USER || 'postgres',
    password: env.DB_PASSWORD || 'postgres',
    host: env.DB_HOST || 'localhost',
    port: Number(env.DB_PORT) || 5432,
  };

  // 1-2. Создаём базу данных через подключение к служебной базе postgres.
  const adminClient = new Client({ ...connectionConfig, database: 'postgres' });
  try {
    await adminClient.connect();
  } catch (err) {
    if (err.code === 'ECONNREFUSED') {
      throw new Error(
        `PostgreSQL не запущен на ${connectionConfig.host}:${connectionConfig.port}. ` +
          'Запустите PostgreSQL (или Docker: docker compose up -d) и повторите команду.'
      );
    }
    if (err.code === '28P01') {
      throw new Error(
        `Ошибка авторизации PostgreSQL для пользователя "${connectionConfig.user}". ` +
          'Проверьте DB_USER и DB_PASSWORD в backend/.env.'
      );
    }
    throw err;
  }

  const exists = await adminClient.query('SELECT 1 FROM pg_database WHERE datname = $1', [dbName]);
  if (exists.rowCount === 0) {
    await adminClient.query(`CREATE DATABASE "${dbName}" ENCODING 'UTF8'`);
    console.log(`База данных "${dbName}" создана.`);
  } else {
    console.log(`База данных "${dbName}" уже существует.`);
  }
  await adminClient.end();

  // 3-4. Применяем схему таблиц и создаём тестовый аккаунт с демо-данными.
  const schemaPath = path.join(__dirname, '..', 'schema.sql');
  const schemaSql = fs.readFileSync(schemaPath, 'utf8');
  const dbClient = new Client({ ...connectionConfig, database: dbName });
  await dbClient.connect();
  try {
    await dbClient.query(schemaSql);
    console.log('Схема таблиц (schema.sql) применена.');

    await seedTestAccount(dbClient, { withDemoData: !process.argv.includes('--no-demo') });
  } finally {
    await dbClient.end();
  }

  console.log('\nГотово! База данных настроена.');
  console.log(`Тестовый аккаунт: ${TEST_EMAIL}`);
  console.log(`Пароль:           ${TEST_PASSWORD}`);
}

main().catch((err) => {
  console.error('Ошибка инициализации базы данных:', err.message);
  process.exit(1);
});
