import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../state/site_controller.dart';
import '../theme/app_theme.dart';
import '../theme/brand.dart';
import '../widgets/ui.dart';

/// Once per phone: the sign-in name and password CADRE shows under Sites → Set up site phone.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _show = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_email.text.trim().isEmpty || _password.text.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    await SiteScope.read(context).signIn(_email.text, _password.text);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final app = SiteScope.of(context);
    final t = Theme.of(context).textTheme;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Brand.night,
        body: Container(
          decoration: const BoxDecoration(gradient: Brand.brandGradient),
          child: SafeArea(
            child: ListView(padding: const EdgeInsets.fromLTRB(24, 40, 24, 24), children: [
              Row(children: [
                const CadreMark(size: 34, inverted: true),
                const SizedBox(width: 10),
                Text('C A D R E', style: AppTheme.display(16, color: Colors.white, weight: FontWeight.w700)),
              ]),
              const SizedBox(height: 40),
              Text('ShiftLink', style: AppTheme.display(32, color: Colors.white)),
              const SizedBox(height: 6),
              Text("The site phone. Officers clock in and out with their fingerprint.",
                  style: t.bodyLarge?.copyWith(color: Brand.onNight)),
              const SizedBox(height: 28),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(Brand.radius), boxShadow: Brand.elevatedShadow),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('Sign in this phone', style: t.titleLarge),
                  const SizedBox(height: 4),
                  Text('Use the sign-in name and password from CADRE: Sites → your site → Set up site phone.', style: t.bodySmall),
                  const SizedBox(height: 18),
                  TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    decoration: const InputDecoration(labelText: 'Sign-in name'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _password,
                    obscureText: !_show,
                    onSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      labelText: 'Password',
                      suffixIcon: IconButton(icon: Icon(_show ? Icons.visibility_off_outlined : Icons.visibility_outlined), onPressed: () => setState(() => _show = !_show)),
                    ),
                  ),
                  if (app.signInError != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: Brand.redSoft, borderRadius: BorderRadius.circular(Brand.radiusSmall)),
                      child: Text(app.signInError!, style: t.bodySmall?.copyWith(color: Brand.red)),
                    ),
                  ],
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white)) : const Text('Sign in'),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
