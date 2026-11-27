import 'package:intl/intl.dart';

final _money = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
final _moneyP = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);
final _dateShort = DateFormat('d MMM, h:mm a');
final _dateOnly = DateFormat('d MMM yyyy');

/// ₹1,23,456 (no paise unless fractional).
String money(num n) {
  final rounded = (n * 100).round() / 100;
  return rounded == rounded.roundToDouble() ? _money.format(rounded) : _moneyP.format(rounded);
}

String dateShort(DateTime? t) => t == null ? '' : _dateShort.format(t.toLocal());
String dateOnly(DateTime? t) => t == null ? '' : _dateOnly.format(t.toLocal());

/// Lot number display: pad pure numbers to 3 digits (001).
String lotLabel(int n) => n.toString().padLeft(3, '0');
