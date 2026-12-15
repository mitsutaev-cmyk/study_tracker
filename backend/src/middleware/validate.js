/**
 * Преобразует ошибки express-validator в ответ 400.
 * Возвращает первое сообщение и полный список ошибок.
 */

const { validationResult } = require('express-validator');

// Возвращает 400 с первым сообщением валидации, если express-validator нашёл ошибки.
const validate = (req, res, next) => {
  const errors = validationResult(req);
  if (errors.isEmpty()) return next();

  const list = errors.array();
  return res.status(400).json({ error: list[0].msg, errors: list });
};

module.exports = { validate };
