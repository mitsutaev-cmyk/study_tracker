// Диалог подтверждения удаления аккаунта.

// Основные части:
// - Требует пароль и слово УДАЛИТЬ, чтобы исключить случайное удаление.
// - _submit возвращает введённый пароль в вызывающий экран.

import 'package:flutter/material.dart';

/// Запрашивает пароль и явное подтверждение перед удалением аккаунта.
/// Возвращает введённый пароль после подтверждения.
class DeleteAccountDialog extends StatefulWidget {
  const DeleteAccountDialog({super.key});

  @override
  State<DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<DeleteAccountDialog> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  static const _confirmationWord = 'УДАЛИТЬ';

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(context, _passwordController.text);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return AlertDialog(
      title: const Text('Удалить аккаунт?'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Все предметы, занятия, задачи, планы и достижения будут '
              'удалены без возможности восстановления.',
              style: TextStyle(color: scheme.error),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _passwordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Пароль',
                prefixIcon: Icon(Icons.lock_outline),
              ),
              validator: (value) =>
                  (value == null || value.isEmpty) ? 'Введите пароль' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _confirmController,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: 'Напишите $_confirmationWord для подтверждения',
                prefixIcon: const Icon(Icons.warning_amber_outlined),
              ),
              validator: (value) => value?.trim().toUpperCase() != _confirmationWord
                  ? 'Введите $_confirmationWord'
                  : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Отмена'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: scheme.error),
          onPressed: _submit,
          child: const Text('Удалить навсегда'),
        ),
      ],
    );
  }
}
