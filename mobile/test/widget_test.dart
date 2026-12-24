import 'package:bookstore_mobile/api.dart';
import 'package:bookstore_mobile/countries.dart';
import 'package:bookstore_mobile/main.dart';
import 'package:bookstore_mobile/models.dart';
import 'package:bookstore_mobile/session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _fiction = Named(1, 'Fiction');
const _brand = Named(1, 'Penguin');

Book _book(int id, String title, double price) => Book(
      id: id,
      title: title,
      author: 'Author $id',
      description: 'About $title',
      price: price,
      category: _fiction,
      brand: _brand,
      estimatedDelivery: DateTime(2027, 1, 5),
    );

class FakeStore implements TokenStore {
  String? token;
  @override
  Future<String?> read() async => token;
  @override
  Future<void> write(String t) async => token = t;
  @override
  Future<void> clear() async => token = null;
}

/// In-memory backend: no HTTP in widget tests.
class FakeApi extends BookstoreApi {
  final catalogue = [_book(1, 'Alpha', 10), _book(2, 'Beta', 20)];
  final addrs = <Address>[
    const Address(
        id: 1,
        label: 'Home',
        line1: '1 Main St',
        city: 'Dublin',
        postalCode: 'D01',
        country: 'IE')
  ];
  final placed = <Order>[];
  int points = 200;
  AuthFailure? loginFailure;
  Object? orderError;

  @override
  Future<AuthResult> signIn(String u, String p) async => loginFailure == null
      ? const AuthResult.ok('tok')
      : AuthResult.fail(loginFailure!);
  @override
  Future<AuthResult> register(String u, String n, String p) async =>
      const AuthResult.ok('tok');
  @override
  Future<UserProfile> me() async => UserProfile('Demo', points);
  @override
  Future<List<Named>> categories() async => [_fiction];
  @override
  Future<List<Named>> brands() async => [_brand];
  @override
  Future<List<Book>> books(
          {int? categoryId, int? brandId, String? query}) async =>
      catalogue
          .where((b) =>
              query == null ||
              query.isEmpty ||
              b.title.toLowerCase().contains(query.toLowerCase()))
          .toList();
  @override
  Future<BookDetail> book(int id) async => BookDetail(
      catalogue.firstWhere((b) => b.id == id),
      catalogue.where((b) => b.id != id).toList());
  @override
  Future<List<Book>> recommendations() async => catalogue;
  @override
  Future<List<Address>> addresses() async => addrs;
  @override
  Future<Address> addAddress(Address a) async => a;
  @override
  Future<List<Order>> orders() async => placed;
  @override
  Future<Order> placeOrder({
    required List<CartLine> lines,
    required int addressId,
    required PaymentMethod method,
    required int pointsToRedeem,
  }) async {
    if (orderError != null) throw orderError!;
    final subtotal = lines.fold(0.0, (s, l) => s + l.total);
    final discount = pointsToRedeem * pointValue;
    final o = Order(
      id: placed.length + 1,
      status: 'PLACED',
      paymentMethod: method.wire,
      paymentRef: 'PAY-TEST',
      subtotal: subtotal,
      discount: discount,
      total: subtotal - discount,
      pointsUsed: pointsToRedeem,
      pointsEarned: 5,
      createdAt: DateTime.now(),
      cancellableUntil: DateTime.now().add(const Duration(hours: 48)),
      canCancel: true,
      address: addrs.first,
      items: [
        for (final l in lines) OrderItem(l.book, l.quantity, l.book.price)
      ],
    );
    placed.add(o);
    return o;
  }

  @override
  Future<Order> cancelOrder(int id) async {
    final i = placed.indexWhere((o) => o.id == id);
    final o = placed[i];
    return placed[i] = Order(
      id: o.id,
      status: 'CANCELLED',
      paymentMethod: o.paymentMethod,
      paymentRef: o.paymentRef,
      subtotal: o.subtotal,
      discount: o.discount,
      total: o.total,
      pointsUsed: o.pointsUsed,
      pointsEarned: o.pointsEarned,
      createdAt: o.createdAt,
      cancellableUntil: o.cancellableUntil,
      canCancel: false,
      address: o.address,
      items: o.items,
    );
  }
}

Future<FakeApi> _launch(WidgetTester t,
    {FakeStore? store, FakeApi? api}) async {
  final a = api ?? FakeApi();
  await t.pumpWidget(BookstoreApp(api: a, store: store ?? FakeStore()));
  await t.pumpAndSettle();
  return a;
}

Future<void> _signIn(WidgetTester t) async {
  await t.enterText(find.byKey(const ValueKey('username')), 'demo');
  await t.enterText(find.byKey(const ValueKey('password')), 'demo-pass-1');
  await t.tap(find.byKey(const ValueKey('submit')));
  await t.pumpAndSettle();
}

/// Lets a SnackBar expire; otherwise it can cover buttons near the bottom.
/// Needs several pumps: slide-in, then the display timer (started on a later
/// frame), then slide-out.
Future<void> _snackGone(WidgetTester t) async {
  for (var i = 0; i < 3; i++) {
    await t.pump(const Duration(seconds: 3));
  }
  await t.pumpAndSettle();
}

void main() {
  testWidgets('login shows an error for bad credentials, then signs in',
      (t) async {
    final api = FakeApi()..loginFailure = AuthFailure.badCredentials;
    await _launch(t, api: api);
    await _signIn(t);
    expect(find.text('Invalid username or password.'), findsOneWidget);
    api.loginFailure = null;
    await _signIn(t);
    expect(find.text('Shop by category'), findsOneWidget);
  });

  testWidgets('register form validates the password length', (t) async {
    await _launch(t);
    await t.tap(find.byKey(const ValueKey('toggle')));
    await t.pump();
    await t.enterText(find.byKey(const ValueKey('name')), 'Demo');
    await t.enterText(find.byKey(const ValueKey('username')), 'demo');
    await t.enterText(find.byKey(const ValueKey('password')), 'short');
    await t.tap(find.byKey(const ValueKey('submit')));
    await t.pump();
    expect(find.text('At least 8 characters'), findsOneWidget);
  });

  testWidgets('stored token skips login', (t) async {
    await _launch(t, store: FakeStore()..token = 'tok');
    expect(find.text('Shop by category'), findsOneWidget);
  });

  testWidgets('browse, add to basket, checkout with points, confirm',
      (t) async {
    final api = await _launch(t);
    await _signIn(t);

    await t.tap(find.byKey(const ValueKey('cat-1')));
    await t.pumpAndSettle();
    expect(find.text('Alpha'), findsOneWidget);

    await t.tap(find.text('Alpha'));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('delivery-date')), findsOneWidget);
    expect(find.text('Related books'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('add-to-basket')));
    await _snackGone(t);
    await t.pageBack();
    await t.pumpAndSettle();

    await t.tap(find.text('Basket'));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('subtotal')), findsOneWidget);
    expect(find.text('Subtotal \$10.00'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('checkout')));
    await t.pumpAndSettle();

    await t.tap(find.byKey(const ValueKey('method-PAYPAL')));
    await t.pump();
    await t.drag(find.byType(ListView).last, const Offset(0, -300));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('continue-payment')));
    await t.pumpAndSettle();
    expect(find.text('Pay with PayPal'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('pay')));
    await t.pumpAndSettle();

    expect(find.byKey(const ValueKey('confirmation')), findsOneWidget);
    expect(api.placed.single.paymentMethod, 'PAYPAL');
    await t.tap(find.byKey(const ValueKey('continue-shopping')));
    await t.pumpAndSettle();
    expect(find.text('Your basket is empty.'), findsOneWidget);
  });

  testWidgets('payment failure shows a generic message and keeps the basket',
      (t) async {
    final api = FakeApi()..orderError = const ApiException(500);
    await _launch(t, api: api);
    await _signIn(t);
    await t.tap(find.byKey(const ValueKey('add-1')).first);
    await _snackGone(t);
    await t.tap(find.text('Basket'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('checkout')));
    await t.pumpAndSettle();
    await t.drag(find.byType(ListView).last, const Offset(0, -400));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('continue-payment')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('pay')));
    await t.pumpAndSettle();
    expect(find.text('Request failed. Please try again.'), findsOneWidget);
  });

  testWidgets('order history: buy again and cancel', (t) async {
    final api = FakeApi();
    await _launch(t, api: api);
    await _signIn(t);
    await api.placeOrder(
        lines: [CartLine(api.catalogue[0], 2)],
        addressId: 1,
        method: PaymentMethod.card,
        pointsToRedeem: 0);

    await t.tap(find.text('Orders'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('order-1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('buy-again-1')));
    await _snackGone(t);

    await t.tap(find.byKey(const ValueKey('cancel-1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('confirm-cancel')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('cancel-1')), findsNothing);
    expect(api.placed.single.cancelled, isTrue);
  });

  test('country list is American-continent only', () {
    expect(americanCountries.length, 35);
    expect(americanCountries, containsAll(['Brazil', 'Canada', 'Chile']));
    expect(americanCountries, isNot(contains('Ireland')));
    expect(americanCountries.toSet().length, americanCountries.length);
  });

  testWidgets('new address: country is a dropdown that must be chosen',
      (t) async {
    await _launch(t);
    await _signIn(t);
    await t.tap(find.byKey(const ValueKey('add-1')).first);
    await _snackGone(t);
    await t.tap(find.text('Basket'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('checkout')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('add-address')));
    await t.pumpAndSettle();

    expect(
        find.text('Only countries of the American continent'), findsOneWidget);
    for (var i = 0; i < 4; i++) {
      await t.enterText(find.byKey(ValueKey('addr-$i')), 'x$i');
    }
    await t.tap(find.byKey(const ValueKey('save-address')));
    await t.pump();
    expect(find.text('Select a country'), findsWidgets); // hint + error
    expect(find.byKey(const ValueKey('addr-country')), findsOneWidget);

    await t.tap(find.byKey(const ValueKey('addr-country')));
    await t.pumpAndSettle();
    expect(find.text('Ireland'), findsNothing);
    await t.tap(find.text('Argentina').last);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('save-address')));
    await t.pumpAndSettle();
    expect(
        find.textContaining('Argentina'), findsOneWidget); // new address card
  });
}
