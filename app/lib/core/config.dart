/// Build-time configuration. Never put secrets here: the app only knows the public API URL.
/// flutter run --dart-define=API_BASE_URL=https://api.exemplo.com.br
class AppConfig {
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://localhost:8000');
  static const apiPrefix = '/api/v1';
}
