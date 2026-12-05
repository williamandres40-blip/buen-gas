class ApiConfig {
  static const String base = String.fromEnvironment(
    'API_URL',
    defaultValue: 'http://127.0.0.1:8000',  // Esta IP es para el emulador de Android
  );

  static String url(String path) => '$base$path';
  static String image(String path) => '$base$path';
}