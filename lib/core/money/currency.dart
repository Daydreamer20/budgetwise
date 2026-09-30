import 'package:meta/meta.dart';

/// An ISO 4217 currency.
@immutable
class Currency {
  /// Creates a currency descriptor.
  const new({
    required this.code,
    required this.fractionDigits,
    required this.symbol,
    required this.name,
  });

  /// ISO 4217 alphabetic code, e.g. `'USD'`.
  final String code;

  /// Number of minor-unit digits, e.g. `2` for USD, `0` for JPY.
  final int fractionDigits;

  /// Display symbol, e.g. `'$'`.
  final String symbol;

  /// English name, e.g. `'US Dollar'`.
  final String name;

  @override
  String toString() => 'Currency($code)';
}

/// Registry of the ISO 4217 currencies BudgetWise supports.
///
/// A subset chosen for a personal-budget app, including the zero-decimal
/// currencies (JPY, KRW, VND, HUF, CLP) whose minor-unit handling differs.
class Currencies {
  new _();

  /// US Dollar.
  static const usd = Currency(
    code: 'USD',
    fractionDigits: 2,
    symbol: r'$',
    name: 'US Dollar',
  );

  /// Euro.
  static const eur = Currency(
    code: 'EUR',
    fractionDigits: 2,
    symbol: '€',
    name: 'Euro',
  );

  /// British Pound.
  static const gbp = Currency(
    code: 'GBP',
    fractionDigits: 2,
    symbol: '£',
    name: 'British Pound',
  );

  /// Swiss Franc.
  static const chf = Currency(
    code: 'CHF',
    fractionDigits: 2,
    symbol: 'CHF ',
    name: 'Swiss Franc',
  );

  /// Japanese Yen (zero decimal digits).
  static const jpy = Currency(
    code: 'JPY',
    fractionDigits: 0,
    symbol: '¥',
    name: 'Japanese Yen',
  );

  /// Chinese Yuan.
  static const cny = Currency(
    code: 'CNY',
    fractionDigits: 2,
    symbol: '¥',
    name: 'Chinese Yuan',
  );

  /// Indian Rupee.
  static const inr = Currency(
    code: 'INR',
    fractionDigits: 2,
    symbol: '₹',
    name: 'Indian Rupee',
  );

  /// South Korean Won (zero decimal digits).
  static const krw = Currency(
    code: 'KRW',
    fractionDigits: 0,
    symbol: '₩',
    name: 'South Korean Won',
  );

  /// Canadian Dollar.
  static const cad = Currency(
    code: 'CAD',
    fractionDigits: 2,
    symbol: r'$',
    name: 'Canadian Dollar',
  );

  /// Australian Dollar.
  static const aud = Currency(
    code: 'AUD',
    fractionDigits: 2,
    symbol: r'$',
    name: 'Australian Dollar',
  );

  /// New Zealand Dollar.
  static const nzd = Currency(
    code: 'NZD',
    fractionDigits: 2,
    symbol: r'$',
    name: 'New Zealand Dollar',
  );

  /// Singapore Dollar.
  static const sgd = Currency(
    code: 'SGD',
    fractionDigits: 2,
    symbol: r'$',
    name: 'Singapore Dollar',
  );

  /// Hong Kong Dollar.
  static const hkd = Currency(
    code: 'HKD',
    fractionDigits: 2,
    symbol: r'$',
    name: 'Hong Kong Dollar',
  );

  /// New Taiwan Dollar.
  static const twd = Currency(
    code: 'TWD',
    fractionDigits: 2,
    symbol: r'$',
    name: 'New Taiwan Dollar',
  );

  /// Mexican Peso.
  static const mxn = Currency(
    code: 'MXN',
    fractionDigits: 2,
    symbol: r'$',
    name: 'Mexican Peso',
  );

  /// Chilean Peso (zero decimal digits).
  static const clp = Currency(
    code: 'CLP',
    fractionDigits: 0,
    symbol: r'$',
    name: 'Chilean Peso',
  );

  /// Brazilian Real.
  static const brl = Currency(
    code: 'BRL',
    fractionDigits: 2,
    symbol: r'R$',
    name: 'Brazilian Real',
  );

  /// South African Rand.
  static const zar = Currency(
    code: 'ZAR',
    fractionDigits: 2,
    symbol: 'R',
    name: 'South African Rand',
  );

  /// Swedish Krona.
  static const sek = Currency(
    code: 'SEK',
    fractionDigits: 2,
    symbol: 'kr',
    name: 'Swedish Krona',
  );

  /// Norwegian Krone.
  static const nok = Currency(
    code: 'NOK',
    fractionDigits: 2,
    symbol: 'kr',
    name: 'Norwegian Krone',
  );

  /// Danish Krone.
  static const dkk = Currency(
    code: 'DKK',
    fractionDigits: 2,
    symbol: 'kr',
    name: 'Danish Krone',
  );

  /// Polish Zloty.
  static const pln = Currency(
    code: 'PLN',
    fractionDigits: 2,
    symbol: 'zł',
    name: 'Polish Zloty',
  );

  /// Czech Koruna.
  static const czk = Currency(
    code: 'CZK',
    fractionDigits: 2,
    symbol: 'Kč',
    name: 'Czech Koruna',
  );

  /// Hungarian Forint (zero decimal digits).
  static const huf = Currency(
    code: 'HUF',
    fractionDigits: 0,
    symbol: 'Ft',
    name: 'Hungarian Forint',
  );

  /// Israeli Shekel.
  static const ils = Currency(
    code: 'ILS',
    fractionDigits: 2,
    symbol: '₪',
    name: 'Israeli Shekel',
  );

  /// UAE Dirham.
  static const aed = Currency(
    code: 'AED',
    fractionDigits: 2,
    symbol: 'د.إ',
    name: 'UAE Dirham',
  );

  /// Saudi Riyal.
  static const sar = Currency(
    code: 'SAR',
    fractionDigits: 2,
    symbol: 'ر.س',
    name: 'Saudi Riyal',
  );

  /// Thai Baht.
  static const thb = Currency(
    code: 'THB',
    fractionDigits: 2,
    symbol: '฿',
    name: 'Thai Baht',
  );

  /// Malaysian Ringgit.
  static const myr = Currency(
    code: 'MYR',
    fractionDigits: 2,
    symbol: 'RM',
    name: 'Malaysian Ringgit',
  );

  /// Indonesian Rupiah.
  static const idr = Currency(
    code: 'IDR',
    fractionDigits: 2,
    symbol: 'Rp',
    name: 'Indonesian Rupiah',
  );

  /// Philippine Peso.
  static const php = Currency(
    code: 'PHP',
    fractionDigits: 2,
    symbol: '₱',
    name: 'Philippine Peso',
  );

  /// Vietnamese Dong (zero decimal digits).
  static const vnd = Currency(
    code: 'VND',
    fractionDigits: 0,
    symbol: '₫',
    name: 'Vietnamese Dong',
  );

  /// Turkish Lira.
  static const try_ = Currency(
    code: 'TRY',
    fractionDigits: 2,
    symbol: '₺',
    name: 'Turkish Lira',
  );

  /// All supported currencies.
  static const List<Currency> all = [
    usd,
    eur,
    gbp,
    chf,
    jpy,
    cny,
    inr,
    krw,
    cad,
    aud,
    nzd,
    sgd,
    hkd,
    twd,
    mxn,
    clp,
    brl,
    zar,
    sek,
    nok,
    dkk,
    pln,
    czk,
    huf,
    ils,
    aed,
    sar,
    thb,
    myr,
    idr,
    php,
    vnd,
    try_,
  ];

  static final Map<String, Currency> _byCode = {
    for (final currency in all) currency.code: currency,
  };

  /// Returns the [Currency] for [code], or `null` if unsupported.
  static Currency? of(String code) => _byCode[code];

  /// Whether [code] is a supported ISO 4217 currency code.
  static bool isSupported(String code) => _byCode.containsKey(code);
}
