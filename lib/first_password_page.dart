import 'package:flutter/material.dart';

import 'api_serves/change_password_api_service.dart';
import 'login_screen.dart';
import 'network/app_error.dart';
import 'widgets/ui.dart';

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
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _again = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (_busy || !validateAndShow(_formKey)) return;
    final password = _password.text.trim();
    setState(() {
      _error = null;
      _busy = true;
    });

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
      appBar: AppBar(),
      bottomNavigationBar: BottomAction(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_error != null) ...[
              AppNote.failed(_error!),
              const SizedBox(height: AppGap.m),
            ],
            AppButton(
              'Save and continue',
              busy: _busy,
              onPressed: () {
                _save();
              },
            ),
          ],
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(AppGap.page, 0, AppGap.page, AppGap.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                      header: true,
                      child: const Text('Choose your password', style: AppText.title)),
                  const SizedBox(height: AppGap.xs),
                  const Text(
                    'You logged in with a temporary password. From now on you use your own.',
                    style: AppText.detail,
                  ),
                  const SizedBox(height: AppGap.xl),
                  AppPasswordField(
                    label: 'New password',
                    hint: 'At least 6 characters',
                    controller: _password,
                    validator: (v) => (v ?? '').trim().length < 6
                        ? 'Use at least 6 characters'
                        : v!.trim() == widget.temporaryPassword
                            ? 'Choose a password other than the temporary one'
                            : null,
                  ),
                  const SizedBox(height: AppGap.l),
                  AppPasswordField(
                    label: 'New password again',
                    controller: _again,
                    last: true,
                    onSubmitted: _save,
                    validator: (v) => (v ?? '').trim() != _password.text.trim()
                        ? 'The two passwords are not the same'
                        : null,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
