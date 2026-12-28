import 'package:flutter/material.dart';

import 'api_serves/change_password_api_service.dart';
import 'login_screen.dart';
import 'network/app_error.dart';
import 'theme/app_colors.dart';

/// After a login with a temporary password: choose your own. The login is saved on the
/// phone only after that, so leaving this page means logging in again.
class FirstPasswordPage extends StatefulWidget {
  final String token;
  final String role;
  final String temporaryPassword;
  final bool chooseGym;

  const FirstPasswordPage({
    super.key,
    required this.token,
    required this.role,
    required this.temporaryPassword,
    this.chooseGym = false,
  });

  @override
  State<FirstPasswordPage> createState() => _FirstPasswordPageState();
}

class _FirstPasswordPageState extends State<FirstPasswordPage> {
  final _password = TextEditingController();
  final _again = TextEditingController();
  bool _show = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final password = _password.text.trim();
    final problem = password.length < 6
        ? 'Use at least 6 characters'
        : password == widget.temporaryPassword
            ? 'Choose a password other than the temporary one'
            : password != _again.text.trim()
                ? 'The two passwords are not the same'
                : null;
    setState(() {
      _error = problem;
      _busy = problem == null;
    });
    if (problem != null) return;

    try {
      final token = await ChangePasswordApiService.firstPassword(
        token: widget.token,
        temporaryPassword: widget.temporaryPassword,
        newPassword: password,
      );
      if (mounted) {
        await openApp(context, token: token, role: widget.role, chooseGym: widget.chooseGym);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = errorText(e);
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(backgroundColor: AppColors.background, elevation: 0),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Choose your password',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'You logged in with a temporary password. From now on you use your own.',
                style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 28),
              _field(_password, 'New password', TextInputAction.next),
              const SizedBox(height: 16),
              _field(_again, 'New password again', TextInputAction.done),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(color: AppColors.error)),
              ],
              const SizedBox(height: 28),
              FilledButton(
                onPressed: _busy ? null : _save,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  minimumSize: const Size.fromHeight(54),
                ),
                child: _busy
                    ? const SizedBox.square(
                        dimension: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                      )
                    : const Text('Save and continue'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(TextEditingController c, String label, TextInputAction action) => TextField(
        controller: c,
        obscureText: !_show,
        textInputAction: action,
        onSubmitted: action == TextInputAction.done && !_busy ? (_) => _save() : null,
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          suffixIcon: IconButton(
            tooltip: _show ? 'Hide password' : 'Show password',
            onPressed: () => setState(() => _show = !_show),
            icon: Icon(_show ? Icons.visibility_off : Icons.visibility),
          ),
        ),
      );
}
