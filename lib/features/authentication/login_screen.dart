import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/bolo_logo.dart';
import '../../core/widgets/common.dart';
import '../../data/repositories/app_controller.dart';

/// Shown only when Firebase is configured. Accounts and roles (custom
/// claims + users/{uid}) are provisioned by `functions/scripts/seed.ts`.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _email = TextEditingController();
  final _pw = TextEditingController();
  String? _error;
  bool _busy = false;

  Future<void> _go() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final err = await ref.read(appControllerProvider.notifier).signIn(_email.text, _pw.text);
    if (mounted) {
      setState(() {
        _busy = false;
        _error = err;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: PhoneFrame(
            child: ListView(padding: const EdgeInsets.all(24), children: [
              const SizedBox(height: 32),
              const Center(child: BoloWordmark(size: 56)),
              const SizedBox(height: 8),
              Center(child: Text('Her Voice. Her Work. Her Impact.', style: Theme.of(context).textTheme.bodySmall)),
              const SizedBox(height: 40),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.person_rounded)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _pw,
                obscureText: true,
                onSubmitted: (_) => _go(),
                decoration: const InputDecoration(labelText: 'Password', prefixIcon: Icon(Icons.lock_rounded)),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!, style: const TextStyle(color: AppColors.danger)),
              ],
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _busy ? null : _go,
                child: _busy
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                    : const Text('Sign in'),
              ),
              const SizedBox(height: 16),
              Text('Demo accounts are created by the seed script (see README → Firebase setup).',
                  style: Theme.of(context).textTheme.bodySmall, textAlign: TextAlign.center),
            ]),
          ),
        ),
      );
}
