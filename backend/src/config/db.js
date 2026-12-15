/**
 * Создаёт pg.Pool для PostgreSQL.
 * BIGINT и NUMERIC приводятся к JS-числам; ошибки пула логируются.
 */

require('./env');
const { Pool, types } = require('pg');

// Возвращать BIGINT (результаты COUNT/SUM) и NUMERIC как JS-числа, а не строки.
types.setTypeParser(20, (val) => parseInt(val, 10));
types.setTypeParser(1700, (val) => parseFloat(val));

const pool = new Pool({
  user: process.env.DB_USER || 'postgres',
  host: process.env.DB_HOST || 'localhost',
  database: process.env.DB_NAME || 'study_tracker',
  password: process.env.DB_PASSWORD || 'password',
  port: Number(process.env.DB_PORT) || 5432,
});

pool.on('error', (err) => {
  console.error('Unexpected PG pool error:', err.message);
});

module.exports = pool;