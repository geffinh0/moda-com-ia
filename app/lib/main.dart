import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'core/api_client.dart';
import 'core/providers.dart';
import 'design/theme.dart';
import 'router.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('pt_BR');
  LicenseRegistry.addLicense(() async* {
    for (final f in ['DMSans', 'InstrumentSerif']) {
      yield LicenseEntryWithLineBreaks([f], await rootBundle.loadString('assets/fonts/OFL-$f.txt'));
    }
  });
  final tokens = TokenStore();
  await tokens.load();
  final container = ProviderContainer(overrides: [tokenStoreProvider.overrideWithValue(tokens)]);
  container.read(apiProvider).onSessionExpired = () => container.read(sessionProvider.notifier).expired();
  await container.read(sessionProvider.notifier).restore();
  runApp(UncontrolledProviderScope(container: container, child: const StylistApp()));
}

class StylistApp extends ConsumerWidget {
  const StylistApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
    title: 'Stylist',
    debugShowCheckedModeBanner: kDebugMode && false,
    theme: buildTheme(),
    locale: const Locale('pt', 'BR'),
    supportedLocales: const [Locale('pt', 'BR')],
    localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate],
    routerConfig: ref.watch(routerProvider),
  );
}
