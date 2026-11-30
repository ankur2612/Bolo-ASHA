import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/routing/router.dart';
import 'core/theme/app_theme.dart';
import 'data/firebase/firebase_bootstrap.dart';
import 'data/local_storage/local_store.dart';
import 'data/repositories/app_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Local storage first: the app must work with zero connectivity.
  final store = HiveStore();
  await Future.wait([
    store.init(),
    initializeDateFormatting(),
    FirebaseBootstrap.init(), // no-op without configuration (DEMO mode)
  ]);
  final container = ProviderContainer(overrides: [storeProvider.overrideWithValue(store)]);
  runApp(UncontrolledProviderScope(container: container, child: const BoloAshaApp()));
  await container.read(appControllerProvider.notifier).init();
}

class BoloAshaApp extends ConsumerWidget {
  const BoloAshaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final lang = ref.watch(appControllerProvider.select((s) => s.language));
    return MaterialApp.router(
      title: 'Bolo ASHA',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      routerConfig: router,
      locale: Locale(lang.code, 'IN'),
      supportedLocales: const [Locale('hi', 'IN'), Locale('kn', 'IN'), Locale('mr', 'IN'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}
