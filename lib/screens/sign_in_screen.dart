import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/officer_repository.dart';
import '../data/sample_repository.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../theme/brand.dart';
import '../widgets/common.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _form = GlobalKey<FormState>();
  final _employee = TextEditingController();
  final _pin = TextEditingController();
  bool _busy = false;
  bool _showPin = false;
  String? _error;

  @override
  void dispose() {
    _employee.dispose();
    _pin.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await AppScope.read(context).signIn(_employee.text, _pin.text);
    } on SignInException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'We couldn\'t reach ShiftLink. Check your connection and try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _useSample() {
    _employee.text = SampleOfficerRepository.sampleEmployeeNumber;
    _pin.text = SampleOfficerRepository.samplePin;
    setState(() => _error = null);
  }

  void _forgotPin() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Forgot your PIN?'),
        content: const Text('For your security, PINs are reset by your company. Ask your site supervisor or HR to issue a new PIN, '
            'then sign in with your employee number and the new PIN.'),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final t = Theme.of(context).textTheme;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Brand.navyDeep,
        body: Container(
          decoration: const BoxDecoration(gradient: Brand.brandGradient),
          child: SafeArea(
            bottom: false,
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight),
                  child: IntrinsicHeight(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(28, 40, 28, 36),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            const BrandMark(size: 44),
                            const SizedBox(width: 12),
                            Text('ShiftLink', style: AppTheme.display(22, color: Colors.white)),
                          ]),
                          const SizedBox(height: 40),
                          Text('Your shift,\nin your pocket.', style: AppTheme.display(32, color: Colors.white, height: 1.15)),
                          const SizedBox(height: 12),
                          Text('Clock in at your site, see your roster and report occurrences — all in one place.',
                              style: t.bodyMedium?.copyWith(color: Brand.onNavyMuted)),
                        ]),
                      ),
                      Expanded(
                        child: Container(
                          decoration: const BoxDecoration(color: Brand.background, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
                          padding: EdgeInsets.fromLTRB(24, 28, 24, 24 + MediaQuery.paddingOf(context).bottom),
                          child: Form(
                            key: _form,
                            child: AutofillGroup(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                                Text('Officer sign in', style: AppTheme.display(20)),
                                const SizedBox(height: 4),
                                Text('Use the employee number on your payslip and the PIN from your supervisor.', style: t.bodySmall),
                                const SizedBox(height: 22),
                                TextFormField(
                                  controller: _employee,
                                  enabled: !_busy,
                                  textCapitalization: TextCapitalization.characters,
                                  textInputAction: TextInputAction.next,
                                  autofillHints: const [AutofillHints.username],
                                  decoration: const InputDecoration(labelText: 'Employee number', prefixIcon: Icon(Icons.badge_outlined), hintText: 'e.g. SEC002'),
                                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter your employee number' : null,
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _pin,
                                  enabled: !_busy,
                                  obscureText: !_showPin,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                                  autofillHints: const [AutofillHints.password],
                                  onFieldSubmitted: (_) => _submit(),
                                  decoration: InputDecoration(
                                    labelText: 'PIN',
                                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                                    suffixIcon: IconButton(
                                      tooltip: _showPin ? 'Hide PIN' : 'Show PIN',
                                      onPressed: () => setState(() => _showPin = !_showPin),
                                      icon: Icon(_showPin ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                                    ),
                                  ),
                                  validator: (v) => (v == null || v.length < 4) ? 'Your PIN has at least 4 digits' : null,
                                ),
                                if (_error != null) ...[
                                  const SizedBox(height: 14),
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(color: Brand.redSoft, borderRadius: BorderRadius.circular(Brand.radiusSmall)),
                                    child: Row(children: [
                                      const Icon(Icons.error_outline_rounded, color: Brand.red, size: 20),
                                      const SizedBox(width: 10),
                                      Expanded(child: Text(_error!, style: t.bodySmall?.copyWith(color: Brand.red))),
                                    ]),
                                  ),
                                ],
                                const SizedBox(height: 20),
                                FilledButton(
                                  onPressed: _busy ? null : _submit,
                                  child: _busy
                                      ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                                      : const Text('Sign in'),
                                ),
                                const SizedBox(height: 6),
                                TextButton(onPressed: _forgotPin, child: const Text('Forgot your PIN?')),
                                const Spacer(),
                                if (app.isSample) ...[
                                  const SizedBox(height: 16),
                                  SampleNotice('Sample mode — no live company is connected. Sign in as the sample officer Lerato Mokoena (SEC002).'),
                                  const SizedBox(height: 8),
                                  OutlinedButton.icon(onPressed: _busy ? null : _useSample, icon: const Icon(Icons.person_outline_rounded), label: const Text('Fill in sample officer')),
                                ],
                              ]),
                            ),
                          ),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
