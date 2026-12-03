import 'package:intl/intl.dart';

/// A currency that can be used as the default for purchase prices.
class Currency {
  const Currency(this.code, this.name, this.countryCode);

  /// ISO 4217 code, e.g. `EUR`.
  final String code;

  /// English name, e.g. `Euro`.
  final String name;

  /// ISO 3166-1 alpha-2 code of the main issuing area (`EU` for the euro).
  /// Empty when unknown, in which case [flag] is empty.
  final String countryCode;

  /// Regional indicator emoji built from [countryCode].
  String get flag => countryCode.isEmpty
      ? ''
      : String.fromCharCodes(
          countryCode.toUpperCase().codeUnits.map((c) => 0x1F1E6 + c - 0x41),
        );

  /// Currency symbol as formatted by the locale-independent intl data.
  String get symbol => NumberFormat.simpleCurrency(name: code).currencySymbol;
}

const List<Currency> currencies = [
  Currency('EUR', 'Euro', 'EU'),
  Currency('USD', 'US dollar', 'US'),
  Currency('GBP', 'British pound', 'GB'),
  Currency('CHF', 'Swiss franc', 'CH'),
  Currency('SEK', 'Swedish krona', 'SE'),
  Currency('NOK', 'Norwegian krone', 'NO'),
  Currency('DKK', 'Danish krone', 'DK'),
  Currency('PLN', 'Polish złoty', 'PL'),
  Currency('CZK', 'Czech koruna', 'CZ'),
  Currency('HUF', 'Hungarian forint', 'HU'),
  Currency('CAD', 'Canadian dollar', 'CA'),
  Currency('AUD', 'Australian dollar', 'AU'),
  Currency('NZD', 'New Zealand dollar', 'NZ'),
  Currency('JPY', 'Japanese yen', 'JP'),
  Currency('KRW', 'South Korean won', 'KR'),
  Currency('CNY', 'Chinese yuan', 'CN'),
  Currency('TWD', 'New Taiwan dollar', 'TW'),
  Currency('HKD', 'Hong Kong dollar', 'HK'),
  Currency('SGD', 'Singapore dollar', 'SG'),
  Currency('THB', 'Thai baht', 'TH'),
  Currency('IDR', 'Indonesian rupiah', 'ID'),
  Currency('INR', 'Indian rupee', 'IN'),
  Currency('AED', 'UAE dirham', 'AE'),
  Currency('ZAR', 'South African rand', 'ZA'),
  Currency('KES', 'Kenyan shilling', 'KE'),
  Currency('ETB', 'Ethiopian birr', 'ET'),
  Currency('MXN', 'Mexican peso', 'MX'),
  Currency('BRL', 'Brazilian real', 'BR'),
  Currency('COP', 'Colombian peso', 'CO'),
  Currency('ARS', 'Argentine peso', 'AR'),
  Currency('CLP', 'Chilean peso', 'CL'),
  Currency('PEN', 'Peruvian sol', 'PE'),
  Currency('CRC', 'Costa Rican colón', 'CR'),
  Currency('GTQ', 'Guatemalan quetzal', 'GT'),
];

/// Currencies offered at the top of the picker.
const List<String> commonCurrencyCodes = ['EUR', 'USD', 'GBP', 'CHF', 'JPY'];

/// Looks up a currency by code. Unknown codes (e.g. from an old backup) fall
/// back to a plain entry so they never crash the UI.
Currency currencyFor(String code) {
  for (final c in currencies) {
    if (c.code == code) return c;
  }
  return Currency(code, code, '');
}
