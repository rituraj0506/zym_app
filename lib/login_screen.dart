import 'package:flutter/material.dart';
import 'package:zymmanagement/network/app_error.dart';
import 'package:dio/dio.dart';
import 'package:zymmanagement/network/dio_client.dart';
import 'package:zymmanagement/network/retry.dart';
import 'package:zymmanagement/account_paused_page.dart';
import 'package:zymmanagement/first_password_page.dart';
import 'package:zymmanagement/network/secure_storge.dart';
import 'package:zymmanagement/user/features/gyms/choose_gym_page.dart';
import 'package:zymmanagement/utils/support_helper.dart';
import 'package:zymmanagement/widgets/ui.dart';

/// Saves the login on this phone and opens the app. [chooseGym]: a member whose plans run
/// at more than one gym picks one first.
Future<void> openApp(
  BuildContext context, {
  required String token,
  required String role,
  bool chooseGym = false,
}) async {
  await SecureStorageService.saveToken(token);
  await SecureStorageService.saveRole(role);
  if (!context.mounted) return;
  if (chooseGym) {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const ChooseGymPage()),
      (route) => false,
    );
    return;
  }
  Navigator.pushNamedAndRemoveUntil(
    context,
    role == "owner" ? "/dashboardScreen" : "/dashboardContainer",
    (route) => false,
  );
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  bool isLoading = false;

  /// Why the last login was refused.
  String? _error;

  final TextEditingController emailController =
  TextEditingController();

  final TextEditingController passwordController =
  TextEditingController();

  Future<void> login() async {
    FocusScope.of(context).unfocus();

    if (isLoading || !validateAndShow(_formKey)) return;

    setState(() {
      isLoading = true;
      _error = null;
    });

    try {
      final response = await DioClient.dio.post(
        "/users/login",
        options: Options(extra: {...RetryInterceptor.safeToRepeat}),
        data: {
          // The server takes either one here.
          "email": emailController.text.trim(),
          "password": passwordController.text.trim(),
        },
      );

      final decoded = response.data;

      if (response.statusCode == 200) {
        final token = decoded["token"];
        final role = decoded["data"]["role"];

        final chooseGym = decoded["data"]["chooseGym"] == true;

        if (!mounted) return;

        if (decoded["data"]["mustChangePassword"] == true) {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => FirstPasswordPage(
                token: token,
                role: role,
                chooseGym: chooseGym,
                temporaryPassword: passwordController.text.trim(),
              ),
            ),
          );
        } else {
          await openApp(context, token: token, role: role, chooseGym: chooseGym);
        }
      } else {
        final message = (decoded["message"] ?? "Login failed").toString();
        final bool isSubscriptionExpired = decoded["isSubscriptionExpired"] == true ||
            message.toLowerCase().contains("subscription has expired");

        if (isSubscriptionExpired) {
          final supportPhone =
              decoded["supportNumber"]?.toString() ?? SupportHelper.superAdminPhone;
          _showSubscriptionExpiredDialog(supportPhone: supportPhone);
        } else {
          showError(message);
        }
      }
    } catch (e) {
      showError(errorText(e));
    }

    if (mounted) {
      setState(() {
        isLoading = false;
      });
    }
  }

  void _showSubscriptionExpiredDialog({required String supportPhone}) {
    final userIdentifier = emailController.text.trim();
    showAppSheet<void>(
      context,
      builder: (ctx) => AppSheet(
        bottom: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            RenewButton(
              phone: supportPhone,
              message:
                  "Hello GymFlow Support, my subscription has expired for my gym account ($userIdentifier). I want to renew my plan.",
              onPressed: () => Navigator.pop(ctx),
            ),
            const SizedBox(height: AppGap.m),
            AppButton.soft(
              "Call GymFlow support",
              wide: true,
              icon: Icons.phone_outlined,
              onPressed: () {
                Navigator.pop(ctx);
                SupportHelper.callSupport(phone: supportPhone);
              },
            ),
          ],
        ),
        children: [
          PausedMessage(
            title: subscriptionEndedTitle,
            text:
                "Your data is safe. Renew with GymFlow support ($supportPhone), then log in again.",
          ),
        ],
      ),
    );
  }

  void showError(String message) {
    if (mounted) setState(() => _error = message);
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.symmetric(horizontal: AppGap.xl, vertical: AppGap.page),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Brand(),
                    const SizedBox(height: 40),
                    Semantics(
                        header: true, child: const Text("Welcome back", style: AppText.title)),
                    const SizedBox(height: AppGap.xs),
                    const Text("Log in to continue.", style: AppText.detail),
                    const SizedBox(height: AppGap.xl),
                    AppTextField(
                      label: "Mobile number or email",
                      hint: "e.g. 9876543210",
                      controller: emailController,
                      keyboardType: TextInputType.emailAddress,
                      validator: (v) => (v ?? "").trim().isEmpty
                          ? "Enter your mobile number or email"
                          : null,
                    ),
                    const SizedBox(height: AppGap.l),
                    AppPasswordField(
                      label: "Password",
                      controller: passwordController,
                      last: true,
                      onSubmitted: login,
                      validator: (v) =>
                          (v ?? "").trim().isEmpty ? "Enter your password" : null,
                    ),
                    const SizedBox(height: AppGap.xl),
                    if (_error != null) ...[
                      AppNote.failed(_error!),
                      const SizedBox(height: AppGap.m),
                    ],
                    AppButton(
                      "Login",
                      busy: isLoading,
                      // Not the Future: it also waits for the next page.
                      onPressed: () {
                        login();
                      },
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
}
