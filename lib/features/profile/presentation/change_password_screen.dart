import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/labeled_field.dart';
import '../../../core/widgets/primary_button.dart';
import '../../auth/application/password_policy.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/presentation/widgets/password_strength_indicator.dart';

/// Which field a change-password error belongs to.
enum PasswordField { current, next, form }

/// A Firebase Auth error code → the message and the field it shows under.
({String message, PasswordField field}) changePasswordError(String code) =>
    switch (code) {
      'wrong-password' || 'invalid-credential' || 'user-mismatch' => (
        message: 'Your current password is incorrect.',
        field: PasswordField.current,
      ),
      'weak-password' => (
        message: 'Choose a stronger password.',
        field: PasswordField.next,
      ),
      'requires-recent-login' => (
        message: 'For security, sign in again and retry.',
        field: PasswordField.form,
      ),
      'network-request-failed' => (
        message: 'No connection. Try again.',
        field: PasswordField.form,
      ),
      'too-many-requests' => (
        message: 'Too many attempts. Try again later.',
        field: PasswordField.form,
      ),
      _ => (
        message: "Couldn't change your password. Try again.",
        field: PasswordField.form,
      ),
    };

/// Change password (both roles; email / password accounts): Current, New
/// (the register screen's rules and checklist) and Confirm. Re-authenticates
/// with the current password, then updates it; you stay signed in. The
/// passwords are never logged (only the error code).
class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() =>
      _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  var _check = evaluatePassword('');
  var _saving = false;
  String? _currentError;
  String? _nextError;
  String? _formError;

  @override
  void initState() {
    super.initState();
    _next.addListener(
      () => setState(() => _check = evaluatePassword(_next.text)),
    );
  }

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _currentError = _nextError = _formError = null);
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .changePassword(
            currentPassword: _current.text,
            newPassword: _next.text,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password changed')),
      );
      context.pop();
    } on FirebaseAuthException catch (e) {
      debugPrint('change password failed: ${e.code}');
      final error = changePasswordError(e.code);
      if (!mounted) return;
      setState(() {
        switch (error.field) {
          case PasswordField.current:
            _currentError = error.message;
          case PasswordField.next:
            _nextError = error.message;
          case PasswordField.form:
            _formError = error.message;
        }
      });
    } catch (e) {
      debugPrint('change password failed: ${e.runtimeType}');
      if (mounted) {
        setState(() => _formError = changePasswordError('').message);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Change password')),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                LabeledField(
                  label: 'Current password',
                  child: TextFormField(
                    key: const ValueKey('current-password'),
                    controller: _current,
                    obscureText: true,
                    autofillHints: const [AutofillHints.password],
                    decoration: InputDecoration(
                      hintText: 'Your current password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      errorText: _currentError,
                    ),
                    validator: (v) => (v == null || v.isEmpty)
                        ? 'Enter your current password'
                        : null,
                  ),
                ),
                const SizedBox(height: 16),
                LabeledField(
                  label: 'New password',
                  child: TextFormField(
                    key: const ValueKey('new-password'),
                    controller: _next,
                    obscureText: true,
                    autofillHints: const [AutofillHints.newPassword],
                    decoration: InputDecoration(
                      hintText: 'At least $passwordMinLength characters',
                      prefixIcon: const Icon(Icons.lock_reset),
                      errorText: _nextError,
                    ),
                    validator: (v) {
                      final value = v ?? '';
                      if (value.isEmpty) return 'Enter a new password';
                      if (!evaluatePassword(value).meetsPolicy) {
                        return 'The new password must meet every rule below';
                      }
                      if (value == _current.text) {
                        return 'Choose a password different from the current one';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(height: 8),
                PasswordStrengthIndicator(check: _check),
                const SizedBox(height: 16),
                LabeledField(
                  label: 'Confirm new password',
                  child: TextFormField(
                    key: const ValueKey('confirm-password'),
                    controller: _confirm,
                    obscureText: true,
                    decoration: const InputDecoration(
                      hintText: 'Type the new password again',
                      prefixIcon: Icon(Icons.lock_outline),
                    ),
                    validator: (v) =>
                        v != _next.text ? "The passwords don't match" : null,
                  ),
                ),
                if (_formError != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    _formError!,
                    key: const ValueKey('change-password-error'),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                PrimaryButton(
                  label: 'Change password',
                  busy: _saving,
                  onPressed: _save,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
