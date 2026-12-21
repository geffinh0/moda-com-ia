import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'config.dart';

/// Error with a user-facing pt-BR message coming from the API envelope.
class ApiException implements Exception {
  ApiException(this.message, {this.code = 'error', this.status, this.details});
  final String message;
  final String code;
  final int? status;
  final Object? details;
  bool get isOffline => code == 'offline';
  @override
  String toString() => message;
}

class TokenStore {
  TokenStore([FlutterSecureStorage? storage]) : _s = storage ?? const FlutterSecureStorage();
  final FlutterSecureStorage _s;
  String? _access;
  String? _refresh;

  Future<void> load() async {
    _access = await _s.read(key: 'access');
    _refresh = await _s.read(key: 'refresh');
  }

  String? get access => _access;
  String? get refresh => _refresh;
  bool get hasSession => _refresh != null;

  Future<void> save(String access, String refresh) async {
    _access = access;
    _refresh = refresh;
    await _s.write(key: 'access', value: access);
    await _s.write(key: 'refresh', value: refresh);
  }

  Future<void> clear() async {
    _access = null;
    _refresh = null;
    await _s.delete(key: 'access');
    await _s.delete(key: 'refresh');
  }
}

/// Thin Dio wrapper: bearer auth, one shared refresh in flight, uniform errors, timeouts.
class ApiClient {
  ApiClient(this.tokens, {Dio? dio, this.onSessionExpired})
    : dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: '${AppConfig.apiBaseUrl}${AppConfig.apiPrefix}',
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 60), // stylist replies from a CPU-hosted model can take ~15 s
              sendTimeout: const Duration(seconds: 60),
            ),
          ) {
    this.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (o, h) {
          final t = tokens.access;
          if (t != null && o.extra['noAuth'] != true) o.headers['Authorization'] = 'Bearer $t';
          h.next(o);
        },
        onError: (e, h) async {
          final req = e.requestOptions;
          if (e.response?.statusCode == 401 && req.extra['retried'] != true && req.extra['noAuth'] != true && tokens.hasSession) {
            final ok = await _refreshOnce();
            if (ok) {
              req.extra['retried'] = true;
              req.headers['Authorization'] = 'Bearer ${tokens.access}';
              try {
                return h.resolve(await this.dio.fetch(req));
              } on DioException catch (e2) {
                return h.next(e2);
              }
            }
            onSessionExpired?.call();
          }
          h.next(e);
        },
      ),
    );
  }

  final Dio dio;
  final TokenStore tokens;
  void Function()? onSessionExpired;
  Completer<bool>? _refreshing;

  Future<bool> _refreshOnce() async {
    if (_refreshing != null) return _refreshing!.future;
    final c = _refreshing = Completer<bool>();
    try {
      final r = await dio.post(
        '/auth/refresh',
        data: {'refresh_token': tokens.refresh},
        options: Options(extra: {'noAuth': true}),
      );
      await tokens.save(r.data['access_token'], r.data['refresh_token']);
      c.complete(true);
    } catch (_) {
      await tokens.clear();
      c.complete(false);
    } finally {
      _refreshing = null;
    }
    return c.future;
  }

  static ApiException toApiException(Object e) {
    if (e is ApiException) return e;
    if (e is DioException) {
      final data = e.response?.data;
      if (data is Map && data['error'] is Map) {
        final err = data['error'] as Map;
        return ApiException(
          err['message']?.toString() ?? 'Erro na requisição.',
          code: err['code']?.toString() ?? 'error',
          status: e.response?.statusCode,
          details: err['details'],
        );
      }
      if (e.type == DioExceptionType.connectionError || e.type == DioExceptionType.connectionTimeout) {
        return ApiException('Sem conexão com o servidor. Verifique sua internet e tente de novo.', code: 'offline');
      }
      if (e.type == DioExceptionType.receiveTimeout) {
        return ApiException('O servidor demorou para responder. Tente de novo.', code: 'timeout');
      }
      return ApiException('Erro inesperado (${e.response?.statusCode ?? 'rede'}).', status: e.response?.statusCode);
    }
    return ApiException('Erro inesperado.');
  }

  Future<T> _wrap<T>(Future<Response> Function() call) async {
    try {
      final r = await call();
      return r.data as T;
    } catch (e) {
      throw toApiException(e);
    }
  }

  Future<T> get<T>(String path, {Map<String, dynamic>? query}) => _wrap(() => dio.get(path, queryParameters: query));
  Future<T> post<T>(String path, [Object? data, bool noAuth = false]) => _wrap(
    () => dio.post(
      path,
      data: data,
      options: Options(extra: {'noAuth': noAuth}),
    ),
  );
  Future<T> put<T>(String path, Object? data) => _wrap(() => dio.put(path, data: data));
  Future<T> patch<T>(String path, Object? data) => _wrap(() => dio.patch(path, data: data));
  Future<void> delete(String path) => _wrap(() => dio.delete(path));

  Future<Map<String, dynamic>> uploadImage(String path, List<int> bytes, String filename) {
    final form = FormData.fromMap({'file': MultipartFile.fromBytes(bytes, filename: filename)});
    return _wrap(() => dio.post(path, data: form));
  }
}
