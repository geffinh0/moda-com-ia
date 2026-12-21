import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'core/providers.dart';
import 'features/auth/auth_screens.dart';
import 'features/discover/color_screen.dart';
import 'features/discover/discover_screen.dart';
import 'features/discover/size_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/profile/measurements_screen.dart';
import 'features/profile/privacy_screen.dart';
import 'features/profile/profile_screen.dart';
import 'features/stylist/stylist_screen.dart';
import 'features/today/today_screen.dart';
import 'features/wardrobe/item_detail_screen.dart';
import 'features/wardrobe/item_form_screen.dart';
import 'features/wardrobe/wardrobe_screen.dart';

class _SessionListenable extends ChangeNotifier {
  void ping() => notifyListeners();
}

final routerProvider = Provider<GoRouter>((ref) {
  final listen = _SessionListenable();
  ref.listen(sessionProvider, (_, _) => listen.ping());
  return GoRouter(
    initialLocation: '/hoje',
    refreshListenable: listen,
    redirect: (context, state) {
      final me = ref.read(sessionProvider);
      final loc = state.matchedLocation;
      final public = loc.startsWith('/bem-vindo');
      if (me == null) return public ? null : '/bem-vindo';
      if (public) return me['onboarding_completed'] == true ? '/hoje' : '/onboarding';
      return null;
    },
    routes: [
      GoRoute(
        path: '/bem-vindo',
        builder: (_, _) => const WelcomeScreen(),
        routes: [
          GoRoute(path: 'entrar', builder: (_, _) => const AuthFormScreen(register: false)),
          GoRoute(path: 'criar-conta', builder: (_, _) => const AuthFormScreen(register: true)),
        ],
      ),
      GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingScreen()),
      GoRoute(
        path: '/peca/nova',
        builder: (_, s) => ItemFormScreen(useCamera: s.uri.queryParameters['foto'] == '1'),
      ),
      GoRoute(
        path: '/peca/:id',
        builder: (_, s) => ItemDetailScreen(id: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/peca/:id/editar',
        builder: (_, s) => ItemFormScreen(editId: s.pathParameters['id']),
      ),
      GoRoute(path: '/cores', builder: (_, _) => const ColorAnalysisScreen()),
      GoRoute(path: '/tamanhos', builder: (_, _) => const SizeAssistantScreen()),
      GoRoute(path: '/medidas', builder: (_, _) => const MeasurementsScreen()),
      GoRoute(path: '/estilo', builder: (_, _) => const OnboardingScreen(editing: true)),
      GoRoute(path: '/privacidade', builder: (_, _) => const PrivacyScreen()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => _Shell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [GoRoute(path: '/hoje', builder: (_, _) => const TodayScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/guarda-roupa', builder: (_, _) => const WardrobeScreen())],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/stylist',
                builder: (_, s) => StylistScreen(prefill: s.uri.queryParameters['q']),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/descobrir', builder: (_, _) => const DiscoverScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/perfil', builder: (_, _) => const ProfileScreen())],
          ),
        ],
      ),
    ],
  );
});

class _Shell extends StatelessWidget {
  const _Shell({required this.shell});
  final StatefulNavigationShell shell;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: shell,
    bottomNavigationBar: NavigationBar(
      selectedIndex: shell.currentIndex,
      onDestinationSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
      destinations: const [
        NavigationDestination(icon: Icon(LucideIcons.sun), label: 'Hoje'),
        NavigationDestination(icon: Icon(LucideIcons.shirt), label: 'Guarda-roupa'),
        NavigationDestination(icon: Icon(LucideIcons.messageCircle), label: 'Stylist'),
        NavigationDestination(icon: Icon(LucideIcons.compass), label: 'Descobrir'),
        NavigationDestination(icon: Icon(LucideIcons.user), label: 'Perfil'),
      ],
    ),
  );
}
