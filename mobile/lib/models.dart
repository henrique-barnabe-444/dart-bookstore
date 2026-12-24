/// REST contract models. Mirrors `backend/app/schemas.py`; change both together.
library;

/// Value of one gift point in currency; must match `POINT_VALUE` in the backend.
const pointValue = 0.10;

/// `$12.50` style price.
String money(double v) => '\$${v.toStringAsFixed(2)}';

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec' //
];

/// `Dec 26, 2026` style date (local time), without pulling in `intl`.
String fmtDate(DateTime d) {
  final l = d.toLocal();
  return '${_months[l.month - 1]} ${l.day}, ${l.year}';
}

/// Category or brand.
class Named {
  final int id;
  final String name;
  const Named(this.id, this.name);
  factory Named.fromJson(Map<String, dynamic> j) =>
      Named(j['id'] as int, j['name'] as String);
}

class Book {
  final int id;
  final String title;
  final String author;
  final String description;
  final double price;
  final Named category;
  final Named brand;
  final DateTime estimatedDelivery;
  const Book({
    required this.id,
    required this.title,
    required this.author,
    required this.description,
    required this.price,
    required this.category,
    required this.brand,
    required this.estimatedDelivery,
  });
  factory Book.fromJson(Map<String, dynamic> j) => Book(
        id: j['id'] as int,
        title: j['title'] as String,
        author: j['author'] as String,
        description: j['description'] as String,
        price: (j['price'] as num).toDouble(),
        category: Named.fromJson(j['category'] as Map<String, dynamic>),
        brand: Named.fromJson(j['brand'] as Map<String, dynamic>),
        estimatedDelivery: DateTime.parse(j['estimated_delivery'] as String),
      );
}

/// A book plus the related books shown under it.
class BookDetail {
  final Book book;
  final List<Book> related;
  const BookDetail(this.book, this.related);
  factory BookDetail.fromJson(Map<String, dynamic> j) => BookDetail(
        Book.fromJson(j),
        (j['related'] as List<dynamic>)
            .map((e) => Book.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class UserProfile {
  final String name;
  final int giftPoints;
  const UserProfile(this.name, this.giftPoints);
  factory UserProfile.fromJson(Map<String, dynamic> j) =>
      UserProfile(j['name'] as String, j['gift_points'] as int);
}

class Address {
  final int? id;
  final String label, line1, city, postalCode, country;
  const Address({
    this.id,
    required this.label,
    required this.line1,
    required this.city,
    required this.postalCode,
    required this.country,
  });
  factory Address.fromJson(Map<String, dynamic> j) => Address(
        id: j['id'] as int,
        label: j['label'] as String,
        line1: j['line1'] as String,
        city: j['city'] as String,
        postalCode: j['postal_code'] as String,
        country: j['country'] as String,
      );
  Map<String, dynamic> toJson() => {
        'label': label,
        'line1': line1,
        'city': city,
        'postal_code': postalCode,
        'country': country,
      };
  String get summary => '$line1, $city $postalCode, $country';
}

/// One basket line; also what the order request is built from.
class CartLine {
  final Book book;
  int quantity;
  CartLine(this.book, this.quantity);
  double get total => book.price * quantity;
}

enum PaymentMethod {
  card('CARD', 'Credit / debit card'),
  paypal('PAYPAL', 'PayPal'),
  cashOnDelivery('CASH_ON_DELIVERY', 'Cash on delivery');

  final String wire;
  final String label;
  const PaymentMethod(this.wire, this.label);
}

class OrderItem {
  final Book book;
  final int quantity;
  final double unitPrice;
  const OrderItem(this.book, this.quantity, this.unitPrice);
  factory OrderItem.fromJson(Map<String, dynamic> j) => OrderItem(
        Book.fromJson(j['book'] as Map<String, dynamic>),
        j['quantity'] as int,
        (j['unit_price'] as num).toDouble(),
      );
}

class Order {
  final int id;
  final String status;
  final String paymentMethod, paymentRef;
  final double subtotal, discount, total;
  final int pointsUsed, pointsEarned;
  final DateTime createdAt, cancellableUntil;
  final bool canCancel;
  final Address address;
  final List<OrderItem> items;
  const Order({
    required this.id,
    required this.status,
    required this.paymentMethod,
    required this.paymentRef,
    required this.subtotal,
    required this.discount,
    required this.total,
    required this.pointsUsed,
    required this.pointsEarned,
    required this.createdAt,
    required this.cancellableUntil,
    required this.canCancel,
    required this.address,
    required this.items,
  });
  bool get cancelled => status == 'CANCELLED';
  factory Order.fromJson(Map<String, dynamic> j) => Order(
        id: j['id'] as int,
        status: j['status'] as String,
        paymentMethod: j['payment_method'] as String,
        paymentRef: j['payment_ref'] as String,
        subtotal: (j['subtotal'] as num).toDouble(),
        discount: (j['discount'] as num).toDouble(),
        total: (j['total'] as num).toDouble(),
        pointsUsed: j['points_used'] as int,
        pointsEarned: j['points_earned'] as int,
        createdAt: DateTime.parse(j['created_at'] as String),
        cancellableUntil: DateTime.parse(j['cancellable_until'] as String),
        canCancel: j['can_cancel'] as bool,
        address: Address.fromJson(j['address'] as Map<String, dynamic>),
        items: (j['items'] as List<dynamic>)
            .map((e) => OrderItem.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}
