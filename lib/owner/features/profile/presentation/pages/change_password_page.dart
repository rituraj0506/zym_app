import 'package:flutter/material.dart';
import 'package:zymmanagement/network/app_error.dart';
import '../../../../../api_serves/change_password_api_service.dart';
import '../../../../../widgets/ui.dart';

class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key});

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _currentPasswordController =
      TextEditingController();
  final TextEditingController _newPasswordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  bool _isLoading = false;

  @override
  void dispose() {
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submitChangePassword() async {
    FocusScope.of(context).unfocus();
    if (_isLoading || !validateAndShow(_formKey)) return;

    final currentPass = _currentPasswordController.text.trim();
    final newPass = _newPasswordController.text.trim();

    setState(() {
      _isLoading = true;
    });

    try {
      final message = await ChangePasswordApiService.changePassword(
        currentPassword: currentPass,
        newPassword: newPass,
      );

      if (!mounted) return;

      showAppMessage(context, message);
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      showAppMessage(context, errorText(e), failed: true);
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  bool get _longEnough => _newPasswordController.text.trim().length >= 6;
  bool get _different =>
      _newPasswordController.text.trim().isNotEmpty &&
      _newPasswordController.text.trim() !=
          _currentPasswordController.text.trim();
  bool get _matches =>
      _confirmPasswordController.text.trim().isNotEmpty &&
      _confirmPasswordController.text.trim() ==
          _newPasswordController.text.trim();

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        appBar: AppBar(title: const Text('Change password')),
        bottomNavigationBar: BottomAction(
          child: AppButton('Update password', busy: _isLoading, onPressed: () {
            _submitChangePassword();
          }),
        ),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Form(
              key: _formKey,
              child: SingleChildScrollView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding:
                    const EdgeInsets.fromLTRB(AppGap.page, AppGap.xs, AppGap.page, AppGap.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'You stay logged in on this phone. Other phones are logged out.',
                      style: AppText.detail,
                    ),
                    const SizedBox(height: AppGap.l),
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AppPasswordField(
                            label: 'Current password',
                            controller: _currentPasswordController,
                            validator: (v) =>
                                (v ?? '').trim().isEmpty ? 'Enter your current password' : null,
                          ),
                          const SizedBox(height: AppGap.l),
                          AppPasswordField(
                            label: 'New password',
                            controller: _newPasswordController,
                            validator: (_) => !_longEnough
                                ? 'Use at least 6 characters'
                                : !_different
                                    ? 'Choose a password other than the current one'
                                    : null,
                          ),
                          const SizedBox(height: AppGap.l),
                          AppPasswordField(
                            label: 'New password again',
                            controller: _confirmPasswordController,
                            last: true,
                            onSubmitted: _submitChangePassword,
                            validator: (_) =>
                                _matches ? null : 'The two passwords are not the same',
                          ),
                          const SizedBox(height: AppGap.l),
                          ListenableBuilder(
                            listenable: Listenable.merge([
                              _currentPasswordController,
                              _newPasswordController,
                              _confirmPasswordController,
                            ]),
                            builder: (_, _) => Column(
                              children: [
                                _rule('At least 6 characters', _longEnough),
                                _rule('Different from the current password', _different),
                                _rule('Both new passwords match', _matches),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _rule(String text, bool ok) {
    return Semantics(
      checked: ok,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Icon(ok ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                size: 18, color: ok ? AppColors.success : AppColors.hint),
            const SizedBox(width: AppGap.s),
            Expanded(
              child: Text(text,
                  style: AppText.detail
                      .copyWith(color: ok ? AppColors.textPrimary : AppColors.textSecondary)),
            ),
          ],
        ),
      ),
    );
  }
}
