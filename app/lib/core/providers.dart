import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api_client.dart';
import 'models.dart';

final tokenStoreProvider = Provider<TokenStore>((ref) => throw UnimplementedError('overridden in main'));

final apiProvider = Provider<ApiClient>((ref) => ApiClient(ref.watch(tokenStoreProvider)));

/// Session state: null = signed out. Holds /me.
class SessionNotifier extends Notifier<Json?> {
  @override
  Json? build() => null;

  ApiClient get _api => ref.read(apiProvider);

  Future<void> restore() async {
    if (!_api.tokens.hasSession) return;
    try {
      state = await _api.get<Json>('/me');
    } on ApiException catch (e) {
      if (!e.isOffline) await _api.tokens.clear();
    }
  }

  Future<void> login(String email, String password) async {
    final t = await _api.post<Json>('/auth/login', {'email': email, 'password': password}, true);
    await _api.tokens.save(t['access_token'], t['refresh_token']);
    state = await _api.get<Json>('/me');
  }

  Future<void> register(String email, String password, String? name) async {
    final t = await _api.post<Json>('/auth/register', {
      'email': email,
      'password': password,
      'display_name': (name?.trim().isEmpty ?? true) ? null : name!.trim(),
      'accept_terms': true,
      'accept_privacy': true,
    }, true);
    await _api.tokens.save(t['access_token'], t['refresh_token']);
    state = await _api.get<Json>('/me');
  }

  Future<void> refreshMe() async => state = await _api.get<Json>('/me');

  Future<void> logout() async {
    final rt = _api.tokens.refresh;
    if (rt != null) {
      try {
        await _api.post('/auth/logout', {'refresh_token': rt}, true);
      } catch (_) {}
    }
    await _api.tokens.clear();
    state = null;
  }

  void expired() => state = null;
}

final sessionProvider = NotifierProvider<SessionNotifier, Json?>(SessionNotifier.new);

final catalogProvider = FutureProvider<Catalog>((ref) async => Catalog(await ref.watch(apiProvider).get<Json>('/catalog')));

final styleProfileProvider = FutureProvider<Json>((ref) => ref.watch(apiProvider).get<Json>('/me/style-profile'));

final measurementsProvider = FutureProvider<List<Json>>(
  (ref) async => List<Json>.from((await ref.watch(apiProvider).get<List>('/me/measurements')).map((e) => Map<String, dynamic>.from(e))),
);

final consentsProvider = FutureProvider<Json>((ref) => ref.watch(apiProvider).get<Json>('/me/consents'));

final insightsProvider = FutureProvider<Json>((ref) => ref.watch(apiProvider).get<Json>('/wardrobe/insights'));

final latestColorProvider = FutureProvider<Json?>((ref) async {
  try {
    return await ref.watch(apiProvider).get<Json>('/color-analysis/latest');
  } on ApiException catch (e) {
    if (e.status == 404) return null;
    rethrow;
  }
});

/// Wardrobe query state used by the Wardrobe screen.
class WardrobeQuery {
  const WardrobeQuery({this.q = '', this.category, this.sort = 'recent', this.filter});
  final String q;
  final String? category;
  final String sort;
  final String? filter; // favoritos | lavar | parados | arquivadas
  WardrobeQuery copy({String? q, String? category, bool clearCategory = false, String? sort, String? filter, bool clearFilter = false}) =>
      WardrobeQuery(
        q: q ?? this.q,
        category: clearCategory ? null : (category ?? this.category),
        sort: sort ?? this.sort,
        filter: clearFilter ? null : (filter ?? this.filter),
      );
  Map<String, dynamic> toQuery(int offset) => {
    if (q.isNotEmpty) 'q': q,
    if (category != null) 'category': category,
    'sort': sort,
    'limit': 40,
    'offset': offset,
    if (filter == 'favoritos') 'favorite': true,
    if (filter == 'lavar') 'laundry': 'dirty',
    if (filter == 'parados') 'not_worn_days': 60,
    if (filter == 'arquivadas') 'archived': true,
  };
  @override
  bool operator ==(Object other) =>
      other is WardrobeQuery && other.q == q && other.category == category && other.sort == sort && other.filter == filter;
  @override
  int get hashCode => Object.hash(q, category, sort, filter);
}

final wardrobeQueryProvider = NotifierProvider<WardrobeQueryNotifier, WardrobeQuery>(WardrobeQueryNotifier.new);

class WardrobeQueryNotifier extends Notifier<WardrobeQuery> {
  @override
  WardrobeQuery build() => const WardrobeQuery();
  void set(WardrobeQuery q) => state = q;
}

final wardrobeProvider = FutureProvider<Json>((ref) {
  final q = ref.watch(wardrobeQueryProvider);
  return ref.watch(apiProvider).get<Json>('/wardrobe', query: q.toQuery(0));
});

final itemProvider = FutureProvider.family<WardrobeItem, String>(
  (ref, id) async => WardrobeItem(await ref.watch(apiProvider).get<Json>('/wardrobe/$id')),
);

final savedOutfitsProvider = FutureProvider<List<Outfit>>(
  (ref) async => (await ref.watch(apiProvider).get<List>('/outfits')).map((o) => Outfit(Map<String, dynamic>.from(o))).toList(),
);

/// Call after any wardrobe mutation.
void invalidateWardrobe(WidgetRef ref) {
  ref.invalidate(wardrobeProvider);
  ref.invalidate(insightsProvider);
}

/// Reads a purpose from GET /me/consents ({"purposes": [{purpose, label, granted}]}).
bool consentGranted(Json consents, String purpose) =>
    (consents['purposes'] as List? ?? const []).any((p) => p['purpose'] == purpose && p['granted'] == true);
