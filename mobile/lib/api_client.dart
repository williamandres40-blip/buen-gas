import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'api_config.dart';

class ApiException implements Exception {
  final int statusCode;
  final String message;
  ApiException(this.statusCode, this.message);
  @override
  String toString() => message;
}

class Api {
  static const Duration _timeout = Duration(seconds: 15);

  static Future<String> _token() async {
    final p = await SharedPreferences.getInstance();
    return p.getString('token') ?? '';
  }

  static Future<Map<String, String>> _headers({bool json = false}) async {
    final t = await _token();
    return {
      'Authorization': 'Bearer $t',
      if (json) 'Content-Type': 'application/json',
    };
  }

  static Future<dynamic> get(String path) async {
    final res = await http.get(
      Uri.parse(ApiConfig.url(path)),
      headers: await _headers(),
    ).timeout(_timeout);
    return _handle(res);
  }

  static Future<dynamic> post(String path, Map<String, dynamic> body) async {
    final res = await http.post(
      Uri.parse(ApiConfig.url(path)),
      headers: await _headers(json: true),
      body: jsonEncode(body),
    ).timeout(_timeout);
    return _handle(res);
  }

  static Future<dynamic> put(String path, Map<String, dynamic> body) async {
    final res = await http.put(
      Uri.parse(ApiConfig.url(path)),
      headers: await _headers(json: true),
      body: jsonEncode(body),
    ).timeout(_timeout);
    return _handle(res);
  }

  static Future<dynamic> delete(String path) async {
    final res = await http.delete(
      Uri.parse(ApiConfig.url(path)),
      headers: await _headers(),
    ).timeout(_timeout);
    return _handle(res);
  }

  static dynamic _handle(http.Response res) {
    if (res.statusCode == 401) {
      SharedPreferences.getInstance().then((p) => p.clear());
      throw ApiException(401, 'Tu sesión expiró. Vuelve a iniciar sesión.');
    }
    if (res.statusCode >= 400) {
      try {
        final b = jsonDecode(res.body);
        throw ApiException(res.statusCode, b['detail']?.toString() ?? 'Error ${res.statusCode}');
      } on ApiException {
        rethrow;
      } catch (_) {
        throw ApiException(res.statusCode, 'Error ${res.statusCode}');
      }
    }
    if (res.body.isEmpty) return null;
    return jsonDecode(res.body);
  }
}