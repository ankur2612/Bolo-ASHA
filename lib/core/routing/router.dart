import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/repositories/app_controller.dart';
import '../../features/anm_dashboard/anm_dashboard_screen.dart';
import '../../features/authentication/login_screen.dart';
import '../../features/beneficiaries/beneficiary_detail_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/home/shell.dart';
import '../../features/my_work/my_work_screen.dart';
import '../../features/settings/language_screen.dart';
import '../../features/settings/profile_screen.dart';
import '../../features/visits/visits_screen.dart';
import '../../features/voice_assistant/voice_screen.dart';
import '../widgets/bolo_logo.dart';

/// Bridges Riverpod state changes to GoRouter redirects.
class _RouterRefresh extends ChangeNotifier {
  _RouterRefresh(Ref ref) {
    ref.listen<AppData>(appControllerProvider, (prev, next) {
      if (prev?.loaded != next.loaded ||
          prev?.user?.id != next.user?.id ||
          prev?.user?.role != next.user?.role ||
          prev?.languageChosen != next.languageChosen) {
        notifyListeners();
      }
    });
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefresh(ref);
  return GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      final app = ref.read(appControllerProvider);
      final loc = state.matchedLocation;
      if (!app.loaded) return loc == '/splash' ? null : '/splash';
      if (app.user == null) return loc == '/login' ? null : '/login';
      if (!app.languageChosen && !app.isAnm) return loc == '/language' ? null : '/language';
      if (app.isAnm && !loc.startsWith('/anm') && loc != '/profile') return '/anm';
      if (!app.isAnm && loc.startsWith('/anm')) return '/';
      if (loc == '/splash' || loc == '/login' || (loc == '/language' && app.languageChosen)) {
        return app.isAnm ? '/anm' : '/';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const _Splash()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/language', builder: (_, _) => const LanguageScreen()),
      GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen()),
      GoRoute(
        path: '/voice',
        pageBuilder: (_, s) => MaterialPage(
          fullscreenDialog: true,
          child: VoiceScreen(
            scenarioId: s.uri.queryParameters['scenario'],
            autostart: s.uri.queryParameters['autostart'] == '1',
            autoplay: s.uri.queryParameters['autoplay'] == '1',
          ),
        ),
      ),
      GoRoute(
        path: '/beneficiary/:id',
        builder: (_, s) => BeneficiaryDetailScreen(id: s.pathParameters['id']!),
      ),
      GoRoute(path: '/anm', builder: (_, _) => const AnmDashboardScreen()),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AshaShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: '/', builder: (_, _) => const HomeScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/visits', builder: (_, _) => const VisitsScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/work', builder: (_, _) => const MyWorkScreen())]),
        ],
      ),
    ],
  );
});

class _Splash extends StatelessWidget {
  const _Splash();
  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Center(child: BoloLogo(size: 96)),
      );
}
