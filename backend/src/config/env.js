/**
 * Загружает backend/.env независимо от рабочей директории.
 * Проверяет наличие JWT_SECRET и завершает процесс без него.
 */

const path = require('path');

// Загружаем backend/.env независимо от текущей рабочей директории.
require('dotenv').config({ path: path.join(__dirname, '..', '..', '.env') });

if (!process.env.JWT_SECRET) {
  console.error('JWT_SECRET is not set. Copy .env.example to .env and fill it in.');
  process.exit(1);
}

module.exports = process.env;
