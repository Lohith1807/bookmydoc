import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';

enum _AuthMode { signIn, register, forgotPassword, recoverySaved }

class AuthBottomSheet extends StatefulWidget {
  const AuthBottomSheet({super.key, this.subtitle});

  final String? subtitle;

  @override
  State<AuthBottomSheet> createState() => _AuthBottomSheetState();
}

class _AuthBottomSheetState extends State<AuthBottomSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _recoveryCodeController = TextEditingController();

  _AuthMode _mode = _AuthMode.signIn;
  bool _obscurePassword = true;
  bool _closeAfterRecovery = false;
  String? _issuedRecoveryCode;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _recoveryCodeController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    setState(() => _error = null);

    final auth = context.read<AuthProvider>();
    try {
      if (_mode == _AuthMode.register) {
        final code = await auth.register(
          name: _nameController.text,
          phone: _phoneController.text,
          password: _passwordController.text,
        );
        if (!mounted) return;
        if (code != null && code.isNotEmpty) {
          setState(() {
            _issuedRecoveryCode = code;
            _closeAfterRecovery = true;
            _mode = _AuthMode.recoverySaved;
          });
          return;
        }
        Navigator.of(context).pop(true);
      } else if (_mode == _AuthMode.forgotPassword) {
        final nextCode = await auth.forgotPassword(
          phone: _phoneController.text,
          recoveryCode: _recoveryCodeController.text,
          newPassword: _passwordController.text,
        );
        if (!mounted) return;
        setState(() {
          _issuedRecoveryCode = nextCode;
          _closeAfterRecovery = false;
          _passwordController.clear();
          _recoveryCodeController.clear();
          _mode = _AuthMode.recoverySaved;
        });
      } else {
        await auth.login(
          phone: _phoneController.text,
          password: _passwordController.text,
        );
        if (!mounted) return;
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    }
  }

  void _switchMode(_AuthMode next) {
    setState(() {
      _mode = next;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isBusy = context.watch<AuthProvider>().isBusy;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: _mode == _AuthMode.recoverySaved
            ? _RecoveryDisplay(
                code: _issuedRecoveryCode ?? '',
                subtitle: _closeAfterRecovery
                    ? 'Save this one-time recovery code in case you ever forget your password.'
                    : 'Your password was updated. Save your new one-time recovery code and sign in.',
                actionLabel: _closeAfterRecovery ? 'Continue' : 'Back to Sign In',
                onContinue: () {
                  if (_closeAfterRecovery) {
                    Navigator.of(context).pop(true);
                  } else {
                    _switchMode(_AuthMode.signIn);
                  }
                },
              )
            : Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: scheme.outlineVariant,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      switch (_mode) {
                        _AuthMode.signIn => 'Patient Sign In',
                        _AuthMode.register => 'Create Patient Account',
                        _AuthMode.forgotPassword => 'Change Password',
                        _AuthMode.recoverySaved => '',
                      },
                      style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    if (_mode == _AuthMode.signIn && widget.subtitle != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        widget.subtitle!,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    if (_mode == _AuthMode.forgotPassword) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Enter your phone number, recovery code, and a new password.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    if (_mode == _AuthMode.register) ...[
                      TextFormField(
                        controller: _nameController,
                        enabled: !isBusy,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Full Name *',
                          hintText: 'e.g. Aarav Sharma',
                          prefixIcon: Icon(Icons.person_outline_rounded),
                        ),
                        validator: (val) {
                          if (_mode != _AuthMode.register) return null;
                          final cleaned = val?.trim() ?? '';
                          if (cleaned.length < 2) return 'Enter your full name';
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextFormField(
                      controller: _phoneController,
                      enabled: !isBusy,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.next,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(10),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Phone Number *',
                        hintText: '10-digit mobile number',
                        prefixIcon: Icon(Icons.phone_outlined),
                      ),
                      validator: (val) {
                        final cleaned = val?.trim() ?? '';
                        if (!RegExp(r'^\d{10}$').hasMatch(cleaned)) {
                          return 'Enter a valid 10-digit phone number';
                        }
                        return null;
                      },
                    ),
                    if (_mode == _AuthMode.forgotPassword) ...[
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _recoveryCodeController,
                        enabled: !isBusy,
                        textInputAction: TextInputAction.next,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(
                          labelText: 'Recovery Code *',
                          hintText: '8-character backup code',
                          prefixIcon: Icon(Icons.vpn_key_outlined),
                        ),
                        validator: (val) {
                          if (_mode != _AuthMode.forgotPassword) return null;
                          if (val == null || val.trim().length < 6) {
                            return 'Enter your recovery code';
                          }
                          return null;
                        },
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _passwordController,
                      enabled: !isBusy,
                      obscureText: _obscurePassword,
                      decoration: InputDecoration(
                        labelText: _mode == _AuthMode.forgotPassword
                            ? 'New Password *'
                            : 'Password *',
                        hintText: _mode == _AuthMode.signIn
                            ? 'Enter password'
                            : 'At least 6 characters',
                        prefixIcon: const Icon(Icons.lock_outline_rounded),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                          onPressed: () =>
                              setState(() => _obscurePassword = !_obscurePassword),
                        ),
                      ),
                      validator: (val) {
                        if (val == null || val.length < 6) {
                          return 'Password must be at least 6 characters';
                        }
                        return null;
                      },
                    ),
                    if (_mode == _AuthMode.signIn)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: isBusy
                              ? null
                              : () => _switchMode(_AuthMode.forgotPassword),
                          child: const Text('Forgot password?'),
                        ),
                      ),
                    if (_error != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: scheme.errorContainer,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _error!,
                          style: TextStyle(color: scheme.onErrorContainer),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: isBusy ? null : _submit,
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: isBusy
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(switch (_mode) {
                              _AuthMode.signIn => 'Sign In',
                              _AuthMode.register => 'Create Account',
                              _AuthMode.forgotPassword => 'Update Password',
                              _AuthMode.recoverySaved => '',
                            }),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: isBusy
                          ? null
                          : () => _switchMode(
                                _mode == _AuthMode.signIn
                                    ? _AuthMode.register
                                    : _AuthMode.signIn,
                              ),
                      child: Text(
                        _mode == _AuthMode.signIn
                            ? 'New patient? Create an account'
                            : 'Already have an account? Sign In',
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _RecoveryDisplay extends StatelessWidget {
  const _RecoveryDisplay({
    required this.code,
    required this.subtitle,
    required this.actionLabel,
    required this.onContinue,
  });

  final String code;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(Icons.shield_outlined, size: 48, color: scheme.primary),
        const SizedBox(height: 12),
        Text(
          'Save Your Recovery Code',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
          decoration: BoxDecoration(
            color: scheme.primaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: SelectableText(
            code,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: 3,
              color: scheme.onPrimaryContainer,
            ),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: code));
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Recovery code copied')),
            );
          },
          icon: const Icon(Icons.copy_rounded, size: 18),
          label: const Text('Copy Code'),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: onContinue,
          child: Text(actionLabel),
        ),
      ],
    );
  }
}
