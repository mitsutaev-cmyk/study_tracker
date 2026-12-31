/**
 * Создание/обновление тестового аккаунта и демо-данных.
 *
 * Запуск вручную (база уже должна существовать, schema.sql применён):
 *   cd backend
 *   npm run db:seed
 *
 * Можно передать флаг --no-demo, чтобы создать пустой тестовый аккаунт без предметов и задач.
 * Email и пароль можно переопределить через TEST_USER_EMAIL и TEST_USER_PASSWORD в .env.
 */

require('../src/config/env');
const bcrypt = require('bcryptjs');

const TEST_EMAIL = (process.env.TEST_USER_EMAIL || 'test@example.com').toLowerCase();
const TEST_PASSWORD = process.env.TEST_USER_PASSWORD || '123456';
const TEST_NAME = 'Тестовый студент';

const DEMO_SUBJECTS = [
  { name: 'Математика', color: '#2196F3' },
  { name: 'Программирование', color: '#4CAF50' },
  { name: 'Английский язык', color: '#FF9800' },
];

// Задачи относительно текущего дня: [смещение в днях, заголовок, заметка, выполнена].
const DEMO_TASKS = [
  [0, 'Повторить формулы по алгебре', 'Линейные и квадратные уравнения', false],
  [0, 'Посмотреть лекцию по Flutter', 'Provider и состояние приложения', true],
  [1, 'Сделать домашнюю работу по английскому', 'Essay на 150 слов', false],
  [1, 'Решить 10 задач по программированию', 'Циклы и массивы', false],
  [3, 'Подготовиться к контрольной', 'Тригонометрия и производные', false],
  [-1, 'Прочитать главу учебника', 'Глава 3: основы баз данных', true],
];

/**
 * Создаёт тестового пользователя (или сбрасывает его пароль) и, при необходимости,
 * наполняет его демо-предметами, занятиями за 7 дней и задачами календаря.
 * Операция идемпотентна: повторный запуск не дублирует демо-данные.
 *
 * @param {{ query: Function }} db объект pg.Pool или pg.Client
 * @param {{ withDemoData?: boolean }} options параметры наполнения
 * @returns {Promise<{ id: number, email: string }>} данные тестового аккаунта
 */
async function seedTestAccount(db, { withDemoData = true } = {}) {
  const passwordHash = await bcrypt.hash(TEST_PASSWORD, 10);

  const userResult = await db.query(
    `INSERT INTO users (email, password, name, bio, daily_goal_minutes, accent_color, avatar)
     VALUES ($1, $2, $3, $4, 60, '#4F46E5', '🎓')
     ON CONFLICT (email) DO UPDATE SET
       password = EXCLUDED.password,
       name = EXCLUDED.name
     RETURNING id, email`,
    [
      TEST_EMAIL,
      passwordHash,
      TEST_NAME,
      'Тестовый аккаунт для проверки функций Study Tracker',
    ]
  );
  const user = userResult.rows[0];

  if (!withDemoData) return user;

  // Предметы.
  for (const subject of DEMO_SUBJECTS) {
    await db.query(
      `INSERT INTO subjects (user_id, name, color)
       SELECT $1::int, $2::varchar, $3::varchar
       WHERE NOT EXISTS (
         SELECT 1 FROM subjects WHERE user_id = $1::int AND name = $2::varchar
       )`,
      [user.id, subject.name, subject.color]
    );
  }

  // Завершённые занятия за последние 7 дней: 45 мин + 60 мин в день (серия 7 дней).
  const sessionsCheck = await db.query(
    'SELECT 1 FROM study_sessions WHERE user_id = $1 LIMIT 1',
    [user.id]
  );
  if (sessionsCheck.rowCount === 0) {
    const subjects = await db.query(
      'SELECT id FROM subjects WHERE user_id = $1 ORDER BY id',
      [user.id]
    );
    let totalMinutes = 0;
    for (let dayOffset = 0; dayOffset < 7; dayOffset += 1) {
      const [morningMinutes, eveningMinutes] = [45, 60];
      const slots = [
        { hoursAgo: 6, minutes: morningMinutes, subjectIdx: dayOffset % subjects.rows.length },
        { hoursAgo: 3, minutes: eveningMinutes, subjectIdx: (dayOffset + 1) % subjects.rows.length },
      ];
      for (const slot of slots) {
        const start = new Date(Date.now() - (dayOffset * 24 + slot.hoursAgo) * 3600 * 1000);
        const duration = slot.minutes * 60;
        const end = new Date(start.getTime() + duration * 1000);
        await db.query(
          `INSERT INTO study_sessions (user_id, subject_id, start_time, end_time, duration)
           VALUES ($1, $2, $3, $4, $5)`,
          [user.id, subjects.rows[slot.subjectIdx].id, start, end, duration]
        );
        totalMinutes += slot.minutes;
      }
    }
    await db.query('UPDATE users SET coins = $1 WHERE id = $2', [totalMinutes, user.id]);
  }

  // Задачи календаря.
  for (const [dayOffset, title, notes, completed] of DEMO_TASKS) {
    const due = new Date();
    due.setDate(due.getDate() + dayOffset);
    const dueDate = [
      due.getFullYear(),
      String(due.getMonth() + 1).padStart(2, '0'),
      String(due.getDate()).padStart(2, '0'),
    ].join('-');
    const completedAt = completed ? new Date(Date.now() - 3600 * 1000) : null;

    await db.query(
      `INSERT INTO tasks (user_id, title, notes, due_date, completed, completed_at)
       SELECT $1::int, $2::varchar, $3::varchar, $4::date, $5::boolean, $6::timestamptz
       WHERE NOT EXISTS (
         SELECT 1 FROM tasks WHERE user_id = $1::int AND title = $2::varchar
       )`,
      [user.id, title, notes, dueDate, completed, completedAt]
    );
  }

  return user;
}

module.exports = { seedTestAccount, TEST_EMAIL, TEST_PASSWORD };

if (require.main === module) {
  const pool = require('../src/config/db');
  const withDemoData = !process.argv.includes('--no-demo');

  seedTestAccount(pool, { withDemoData })
    .then(async () => {
      console.log(`Тестовый аккаунт готов: ${TEST_EMAIL} (пароль: ${TEST_PASSWORD})`);
      console.log(
        withDemoData
          ? 'Демо-предметы, занятия за 7 дней и задачи добавлены.'
          : 'Создан пустой аккаунт без демо-данных.'
      );
      await pool.end();
    })
    .catch(async (err) => {
      console.error('Не удалось создать тестовый аккаунт:', err.message);
      if (err.code === 'ECONNREFUSED') {
        console.error('PostgreSQL не запущен или недоступен по адресу из backend/.env.');
      } else if (err.code === '3D000') {
        console.error('База данных не найдена. Выполните: npm run db:setup');
      } else if (err.code === '42P01') {
        console.error('Таблицы не найдены. Примените schema.sql или выполните: npm run db:setup');
      }
      await pool.end();
      process.exit(1);
    });
}
