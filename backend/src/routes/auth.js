/**
 * Аккаунт и профиль: register/login/me/profile/password/email/avatar/delete.
 * decodeAvatar проверяет MIME-сигнатуру и размер файла, removeAvatarFile удаляет старый файл.
 * Все операции с данными требуют authenticateToken и подтверждают пароль где нужно.
 */

const crypto = require('crypto');
const fs = require('fs');
const path = require('path');
const express = require('express');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const { body } = require('express-validator');
const pool = require('../config/db');
const { authenticateToken } = require('../middleware/auth');
const { validate } = require('../middleware/validate');

const router = express.Router();

const signToken = (userId) =>
  jwt.sign({ userId }, process.env.JWT_SECRET, {
    expiresIn: process.env.JWT_EXPIRES_IN || '7d',
  });

const publicUser = (u) => ({
  id: u.id,
  email: u.email,
  name: u.name,
  coins: u.coins ?? 0,
  avatar: u.avatar ?? '🎓',
  bio: u.bio ?? '',
  daily_goal_minutes: u.daily_goal_minutes ?? 60,
  accent_color: u.accent_color ?? '#4F46E5',
  theme_mode: u.theme_mode ?? 'system',
});

const USER_COLUMNS =
  'id, email, name, coins, avatar, bio, daily_goal_minutes, accent_color, theme_mode';

const uploadsDir = path.join(__dirname, '..', 'uploads');
fs.mkdirSync(uploadsDir, { recursive: true });

const AVATAR_MAX_BYTES = 2 * 1024 * 1024;
const AVATAR_TYPES = {
  'image/png': {
    ext: 'png',
    matches: (b) => b.length >= 8 &&
      b.subarray(0, 8).equals(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a])),
  },
  'image/jpeg': {
    ext: 'jpg',
    matches: (b) => b.length >= 3 && b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff,
  },
  'image/webp': {
    ext: 'webp',
    matches: (b) => b.length >= 12 &&
      b.toString('ascii', 0, 4) === 'RIFF' && b.toString('ascii', 8, 12) === 'WEBP',
  },
  'image/gif': {
    ext: 'gif',
    matches: (b) => b.length >= 6 && ['GIF87a', 'GIF89a'].includes(b.toString('ascii', 0, 6)),
  },
};

function decodeAvatar(dataUrl) {
  const match = /^data:(image\/(?:png|jpeg|jpg|webp|gif));base64,([\s\S]+)$/i.exec(dataUrl || '');
  if (!match) {
    throw Object.assign(new Error('Некорректный формат изображения'), {
      code: 'AVATAR_INVALID',
    });
  }
  const mime = match[1].toLowerCase().replace('image/jpg', 'image/jpeg');
  const buffer = Buffer.from(match[2].replace(/\s/g, ''), 'base64');
  if (!buffer.length || buffer.length > AVATAR_MAX_BYTES) {
    throw Object.assign(new Error('Изображение должно быть не больше 2 МБ'), {
      code: 'AVATAR_TOO_LARGE',
    });
  }
  if (!AVATAR_TYPES[mime] || !AVATAR_TYPES[mime].matches(buffer)) {
    throw Object.assign(new Error('Поддерживаются PNG, JPEG, WebP и GIF'), {
      code: 'AVATAR_INVALID',
    });
  }
  return { buffer, ext: AVATAR_TYPES[mime].ext };
}

function removeAvatarFile(avatar) {
  if (typeof avatar !== 'string') return;
  const match = /^\/uploads\/([A-Za-z0-9._-]+)$/.exec(avatar);
  if (!match || match[1].includes('..')) return;
  fs.unlink(path.join(uploadsDir, match[1]), () => {});
}

// Регистрация
router.post('/register',
  body('email').isEmail().withMessage('Некорректный email').normalizeEmail(),
  body('password').isLength({ min: 6 }).withMessage('Пароль должен быть не короче 6 символов'),
  body('name').optional().trim().isLength({ max: 255 }),
  validate,
  async (req, res) => {
    try {
      const { email, password, name } = req.body;
      const hashedPassword = await bcrypt.hash(password, 10);

      const result = await pool.query(
        `INSERT INTO users (email, password, name) VALUES ($1, $2, $3) RETURNING ${USER_COLUMNS}`,
        [email, hashedPassword, name || null]
      );

      const user = result.rows[0];
      res.status(201).json({ user: publicUser(user), token: signToken(user.id) });
    } catch (err) {
      if (err.code === '23505') {
        return res.status(409).json({ error: 'Пользователь с таким email уже существует' });
      }
      console.error(err);
      res.status(500).json({ error: 'Registration failed' });
    }
  }
);

// Вход
router.post('/login',
  body('email').isEmail().withMessage('Некорректный email').normalizeEmail(),
  body('password').notEmpty().withMessage('Введите пароль'),
  validate,
  async (req, res) => {
    try {
      const { email, password } = req.body;
      const result = await pool.query('SELECT * FROM users WHERE email = $1', [email]);
      const user = result.rows[0];

      // Одинаковое сообщение для обоих случаев, чтобы нельзя было перебрать email
      if (!user || !(await bcrypt.compare(password, user.password))) {
        return res.status(401).json({ error: 'Неверный email или пароль' });
      }

      res.json({ user: publicUser(user), token: signToken(user.id) });
    } catch (err) {
      console.error(err);
      res.status(500).json({ error: 'Login failed' });
    }
  }
);

// Проверка токена / текущего пользователя
const me = async (req, res) => {
  try {
    const result = await pool.query(
      `SELECT ${USER_COLUMNS} FROM users WHERE id = $1`,
      [req.userId]
    );
    if (result.rows.length === 0) return res.status(401).json({ error: 'User not found' });
    res.json({ user: publicUser(result.rows[0]) });
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: 'Failed to fetch user' });
  }
};
router.get('/validate', authenticateToken, me);
router.get('/me', authenticateToken, me);

// Обновление настроек профиля
router.patch('/profile',
  authenticateToken,
  body('name').optional().trim().isLength({ min: 1, max: 255 })
    .withMessage('Имя должно быть от 1 до 255 символов'),
  body('bio').optional().isString().isLength({ max: 500 })
    .withMessage('Био не длиннее 500 символов'),
  body('avatar').optional().isString().isLength({ max: 16 })
    .withMessage('Некорректный аватар'),
  body('daily_goal_minutes').optional().isInt({ min: 5, max: 720 })
    .withMessage('Цель дня должна быть от 5 до 720 минут').toInt(),
  body('accent_color').optional().matches(/^#[0-9A-Fa-f]{6}$/)
    .withMessage('Цвет должен быть в формате #RRGGBB'),
  body('theme_mode').optional().isIn(['system', 'light', 'dark'])
    .withMessage('Некорректная тема'),
  validate,
  async (req, res) => {
    try {
      const fields = [];
      const values = [];
      const set = (column, value) => {
        values.push(value);
        fields.push(`${column} = $${values.length}`);
      };

      const {
        name,
        bio,
        avatar,
        daily_goal_minutes: dailyGoalMinutes,
        accent_color: accentColor,
        theme_mode: themeMode,
      } = req.body;

      const previousAvatar = avatar === undefined
        ? null
        : await pool.query('SELECT avatar FROM users WHERE id = $1', [req.userId]);

      if (name !== undefined) set('name', name);
      if (bio !== undefined) set('bio', bio);
      if (avatar !== undefined) set('avatar', avatar);
      if (dailyGoalMinutes !== undefined) set('daily_goal_minutes', dailyGoalMinutes);
      if (accentColor !== undefined) set('accent_color', accentColor);
      if (themeMode !== undefined) set('theme_mode', themeMode);

      if (fields.length === 0) {
        return res.status(400).json({ error: 'Нет данных для обновления' });
      }

      values.push(req.userId);
      const result = await pool.query(
        `UPDATE users SET ${fields.join(', ')} WHERE id = $${values.length}
         RETURNING ${USER_COLUMNS}`,
        values
      );

      const oldAvatar = previousAvatar?.rows[0]?.avatar;
      if (oldAvatar && oldAvatar !== result.rows[0].avatar) {
        removeAvatarFile(oldAvatar);
      }

      res.json({ user: publicUser(result.rows[0]) });
    } catch (err) {
      console.error(err);
      res.status(500).json({ error: 'Failed to update profile' });
    }
  }
);

// JWT не хранит состояние на сервере: клиент просто удаляет токен
router.post('/logout', authenticateToken, (req, res) => {
  res.json({ message: 'Logged out' });
});

// Смена пароля
router.post('/change-password',
  authenticateToken,
  body('old_password').notEmpty().withMessage('Введите текущий пароль'),
  body('new_password').isLength({ min: 6 }).withMessage('Новый пароль должен быть не короче 6 символов'),
  validate,
  async (req, res) => {
    try {
      const { old_password: oldPassword, new_password: newPassword } = req.body;
      const result = await pool.query('SELECT password FROM users WHERE id = $1', [req.userId]);
      const user = result.rows[0];

      if (!user || !(await bcrypt.compare(oldPassword, user.password))) {
        return res.status(400).json({ error: 'Текущий пароль неверен' });
      }

      const hashed = await bcrypt.hash(newPassword, 10);
      await pool.query('UPDATE users SET password = $1 WHERE id = $2', [hashed, req.userId]);
      res.json({ message: 'Password changed' });
    } catch (err) {
      console.error(err);
      res.status(500).json({ error: 'Failed to change password' });
    }
  }
);

// Загрузка фото-аватара. Изображение проверяется, сохраняется файлом, а его
// путь /uploads/... сохраняется в записи пользователя.
router.post('/avatar',
  authenticateToken,
  body('avatar').isString().withMessage('Некорректное изображение'),
  validate,
  async (req, res) => {
    let filename;
    try {
      const { buffer, ext } = decodeAvatar(req.body.avatar);
      filename = `avatar-${req.userId}-${Date.now()}-${crypto.randomBytes(4).toString('hex')}.${ext}`;
      await fs.promises.writeFile(path.join(uploadsDir, filename), buffer);

      const avatar = `/uploads/${filename}`;
      const old = await pool.query('SELECT avatar FROM users WHERE id = $1', [req.userId]);
      const result = await pool.query(
        `UPDATE users SET avatar = $1 WHERE id = $2 RETURNING ${USER_COLUMNS}`,
        [avatar, req.userId]
      );
      if (result.rows.length === 0) {
        return res.status(401).json({ error: 'User not found' });
      }
      if (old.rows[0]) removeAvatarFile(old.rows[0].avatar);
      res.json({ user: publicUser(result.rows[0]) });
    } catch (err) {
      if (filename) {
        await fs.promises.unlink(path.join(uploadsDir, filename)).catch(() => {});
      }
      if (err.code === 'AVATAR_INVALID' || err.code === 'AVATAR_TOO_LARGE') {
        return res.status(400).json({ error: err.message });
      }
      console.error(err);
      res.status(500).json({ error: 'Failed to upload avatar' });
    }
  }
);

// Смена email, но только после подтверждения текущего пароля.
router.patch('/email',
  authenticateToken,
  body('new_email').isEmail().withMessage('Некорректный email').normalizeEmail(),
  body('password').notEmpty().withMessage('Введите текущий пароль'),
  validate,
  async (req, res) => {
    const email = req.body.new_email.trim().toLowerCase();
    try {
      const taken = await pool.query(
        'SELECT id FROM users WHERE email = $1 AND id <> $2',
        [email, req.userId]
      );
      if (taken.rowCount > 0) {
        return res.status(409).json({ error: 'Этот email уже используется' });
      }

      const current = await pool.query(
        'SELECT password FROM users WHERE id = $1',
        [req.userId]
      );
      if (!current.rows[0] || !(await bcrypt.compare(req.body.password, current.rows[0].password))) {
        return res.status(400).json({ error: 'Неверный пароль' });
      }

      const result = await pool.query(
        `UPDATE users SET email = $1 WHERE id = $2 RETURNING ${USER_COLUMNS}`,
        [email, req.userId]
      );
      if (result.rows.length === 0) {
        return res.status(401).json({ error: 'User not found' });
      }
      res.json({ user: publicUser(result.rows[0]) });
    } catch (err) {
      if (err.code === '23505') {
        return res.status(409).json({ error: 'Этот email уже используется' });
      }
      console.error(err);
      res.status(500).json({ error: 'Failed to change email' });
    }
  }
);

// Безвозвратно удаляет аккаунт и все связанные записи (ON DELETE CASCADE).
router.delete('/account',
  authenticateToken,
  body('password').notEmpty().withMessage('Введите пароль'),
  validate,
  async (req, res) => {
    try {
      const current = await pool.query(
        'SELECT password, avatar FROM users WHERE id = $1',
        [req.userId]
      );
      if (!current.rows[0] || !(await bcrypt.compare(req.body.password, current.rows[0].password))) {
        return res.status(400).json({ error: 'Неверный пароль' });
      }

      await pool.query('DELETE FROM users WHERE id = $1', [req.userId]);
      removeAvatarFile(current.rows[0].avatar);
      res.json({ message: 'Аккаунт удалён' });
    } catch (err) {
      console.error(err);
      res.status(500).json({ error: 'Failed to delete account' });
    }
  }
);

module.exports = router;