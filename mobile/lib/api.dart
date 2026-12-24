/// Backend access, isolated behind [BookstoreApi] so UI and tests never touch HTTP.
library;

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';

/// Token missing, expired or rejected: the UI should return to login.
class UnauthorizedException implements Exception {}

/// Non-2xx response. Only the status is kept: server bodies are never shown.
class ApiException implements Exception {
  final int status;
  const ApiException(this.status);
}

/// Why a sign-in/registration failed; the UI maps this to a short message.
enum AuthFailure { badCredentials, usernameTaken, invalidInput, unreachable }

/// Outcome of sign-in/registration: exactly one of [token] or [failure] is set.
class AuthResult {
  final String? token;
  final AuthFailure? failure;
  const AuthResult.ok(String this.token) : failure = null;
  const AuthResult.fail(AuthFailure this.failure) : token = null;
}

/// Contract the UI depends on; swap for a fake in tests.
abstract class BookstoreApi {
  /// Bearer token for authenticated calls; set after sign-in, null when signed out.
  String? token;

  /// Called when the server rejects the token so the app can return to login.
  void Function()? onUnauthorized;

  Future<AuthResult> signIn(String username, String password);
  Future<AuthResult> register(String username, String name, String password);
  Future<UserProfile> me();
  Future<List<Named>> categories();
  Future<List<Named>> brands();
  Future<List<Book>> books({int? categoryId, int? brandId, String? query});
  Future<BookDetail> book(int id);
  Future<List<Book>> recommendations();
  Future<List<Address>> addresses();
  Future<Address> addAddress(Address address);
  Future<List<Order>> orders();
  Future<Order> placeOrder({
    required List<CartLine> lines,
    required int addressId,
    required PaymentMethod method,
    required int pointsToRedeem,
  });
  Future<Order> cancelOrder(int id);
}

/// REST implementation. 10.0.2.2 is the host machine as seen from the Android
/// emulator. The default is plain HTTP, which only debug builds may use (and
/// only to 10.0.2.2); production must pass an https `API_BASE`.
class HttpBookstoreApi extends BookstoreApi {
  static const baseUrl =
      String.fromEnvironment('API_BASE', defaultValue: 'http://10.0.2.2:8000');
  static const _timeout = Duration(seconds: 10);

  final http.Client _client;
  HttpBookstoreApi(this._client);

  /// Sends with the bearer token and a timeout (no infinite waits).
  /// Throws [UnauthorizedException] on 401 (after notifying the app) and
  /// [ApiException] on other non-2xx.
  Future<dynamic> _send(String method, String path,
      {Object? body, Map<String, String>? query}) async {
    final t = token;
    if (t == null) throw UnauthorizedException();
    final r = await _raw(method, path, body: body, query: query, token: t);
    if (r.statusCode == 401) {
      onUnauthorized?.call();
      throw UnauthorizedException();
    }
    if (r.statusCode < 200 || r.statusCode >= 300) {
      throw ApiException(r.statusCode);
    }
    return jsonDecode(utf8.decode(r.bodyBytes));
  }

  Future<http.Response> _raw(String method, String path,
      {Object? body, Map<String, String>? query, String? token}) async {
    final req = http.Request(
        method, Uri.parse('$baseUrl$path').replace(queryParameters: query));
    if (token != null) req.headers['Authorization'] = 'Bearer $token';
    if (body != null) {
      req.headers['Content-Type'] = 'application/json';
      req.body = jsonEncode(body);
    }
    return http.Response.fromStream(await _client.send(req).timeout(_timeout));
  }

  /// Credentials are sent once, never stored; server error bodies are never shown.
  Future<AuthResult> _auth(String path, Map<String, String> body) async {
    try {
      final r = await _raw('POST', path, body: body);
      if (r.statusCode == 200 || r.statusCode == 201) {
        final t = (jsonDecode(r.body) as Map<String, dynamic>)['access_token'];
        if (t is String) return AuthResult.ok(t);
      }
      return AuthResult.fail(switch (r.statusCode) {
        409 => AuthFailure.usernameTaken,
        422 => AuthFailure.invalidInput,
        _ => AuthFailure.badCredentials,
      });
    } catch (_) {
      return const AuthResult.fail(AuthFailure.unreachable);
    }
  }

  @override
  Future<AuthResult> signIn(String username, String password) =>
      _auth('/auth/login', {'username': username, 'password': password});

  @override
  Future<AuthResult> register(String username, String name, String password) =>
      _auth('/auth/register',
          {'username': username, 'name': name, 'password': password});

  List<T> _list<T>(dynamic json, T Function(Map<String, dynamic>) f) =>
      (json as List<dynamic>).map((e) => f(e as Map<String, dynamic>)).toList();

  @override
  Future<UserProfile> me() async =>
      UserProfile.fromJson(await _send('GET', '/me') as Map<String, dynamic>);

  @override
  Future<List<Named>> categories() async =>
      _list(await _send('GET', '/categories'), Named.fromJson);

  @override
  Future<List<Named>> brands() async =>
      _list(await _send('GET', '/brands'), Named.fromJson);

  @override
  Future<List<Book>> books(
          {int? categoryId, int? brandId, String? query}) async =>
      _list(
          await _send('GET', '/books', query: {
            if (categoryId != null) 'category_id': '$categoryId',
            if (brandId != null) 'brand_id': '$brandId',
            if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
          }),
          Book.fromJson);

  @override
  Future<BookDetail> book(int id) async => BookDetail.fromJson(
      await _send('GET', '/books/$id') as Map<String, dynamic>);

  @override
  Future<List<Book>> recommendations() async =>
      _list(await _send('GET', '/recommendations'), Book.fromJson);

  @override
  Future<List<Address>> addresses() async =>
      _list(await _send('GET', '/addresses'), Address.fromJson);

  @override
  Future<Address> addAddress(Address address) async =>
      Address.fromJson(await _send('POST', '/addresses', body: address.toJson())
          as Map<String, dynamic>);

  @override
  Future<List<Order>> orders() async =>
      _list(await _send('GET', '/orders'), Order.fromJson);

  @override
  Future<Order> placeOrder({
    required List<CartLine> lines,
    required int addressId,
    required PaymentMethod method,
    required int pointsToRedeem,
  }) async =>
      Order.fromJson(await _send('POST', '/orders', body: {
        'items': [
          for (final l in lines) {'book_id': l.book.id, 'quantity': l.quantity}
        ],
        'address_id': addressId,
        'payment_method': method.wire,
        'points_to_redeem': pointsToRedeem,
      }) as Map<String, dynamic>);

  @override
  Future<Order> cancelOrder(int id) async => Order.fromJson(
      await _send('POST', '/orders/$id/cancel') as Map<String, dynamic>);
}

/// Short user-facing message for a failed call; never exposes server details.
String friendlyError(Object e) => switch (e) {
      UnauthorizedException() => 'Session expired. Please sign in again.',
      ApiException(status: 409) => 'That action is no longer possible.',
      ApiException(status: 422) => 'Some details were not accepted.',
      ApiException() => 'Request failed. Please try again.',
      _ => 'Cannot reach the server. Check your connection.',
    };
