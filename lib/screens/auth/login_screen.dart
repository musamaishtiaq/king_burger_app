import 'package:flutter/material.dart';

import '../../api/api_exception.dart';
import '../../services/app_mode_service.dart';
import '../../services/auth_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_theme_extensions.dart';
import '../../utils/layout_breakpoints.dart';
import '../launch/app_launch_screen.dart';
import '../launch/mode_selection_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.onAuthenticated});

  final VoidCallback onAuthenticated;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _error = null);

    try {
      await AuthService.instance.login(
        email: _emailController.text,
        password: _passwordController.text,
      );
      if (!mounted) return;
      widget.onAuthenticated();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not sign in. Check your connection.');
    }
  }

  Future<void> _openRegister() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RegisterScreen(onAuthenticated: widget.onAuthenticated),
      ),
    );
  }

  Future<void> _changeDeviceMode() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ModeSelectionScreen(
          onModeSelected: () {
            Navigator.pop(context);
            AppLaunchController.instance.requestRestart();
          },
        ),
      ),
    );
  }

  Future<void> _useFreeMode() async {
    await AppModeService.instance.clearMode();
    AppLaunchController.instance.requestRestart();
  }

  @override
  Widget build(BuildContext context) {
    final busy = AuthService.instance.isBusy;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Primary account'),
        actions: [
          TextButton(onPressed: _changeDeviceMode, child: const Text('Change mode')),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: contentMaxWidth(context)),
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                horizontalScreenPadding(context),
                32,
                horizontalScreenPadding(context),
                24,
              ),
              children: [
                Icon(
                  Icons.storefront_outlined,
                  size: 72,
                  color: AppColors.primary.withValues(alpha: 0.9),
                ),
                const SizedBox(height: 16),
                Text(
                  'Sign in to your shop',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Cloud sync, secondary devices, and kitchen displays require a shop account.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: context.colorScheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 28),
                Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return 'Enter your email';
                          }
                          if (!v.contains('@')) return 'Enter a valid email';
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        decoration: InputDecoration(
                          labelText: 'Password',
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                            onPressed: () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                          ),
                        ),
                        validator: (v) {
                          if (v == null || v.isEmpty) {
                            return 'Enter your password';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: busy ? null : _submit,
                  child: busy
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Sign in'),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: busy ? null : _openRegister,
                  child: const Text('Create a new shop account'),
                ),
                TextButton(
                  onPressed: busy ? null : _useFreeMode,
                  child: const Text('Continue without cloud sync'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
