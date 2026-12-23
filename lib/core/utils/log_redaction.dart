import 'dart:convert';

/// What a log shows instead of a hidden value.
const hiddenLogValue = '*****';

/// Words (or their beginnings: "addresses", "licence") that mark a field as
/// a secret or as personal data.
const _privateWords = [
  'authorization',
  'cookie',
  'token',
  'secret',
  'password',
  'phone',
  'mobile',
  'email',
  'address',
  'national',
  'citizen',
  'passport',
  'licens',
  'licenc',
  'plate',
  'birth',
  'account',
  'promptpay',
  'emergency',
];

/// Short words that only count whole: "pinned" is not a PIN.
const _privateWholeWords = {'otp', 'pin', 'dob', 'tel'};

/// Names of things. Any other `…name` is taken for a person's.
const _thingNames = {
  'restaurant',
  'bank',
  'vehicle',
  'service',
  'area',
  'zone',
  'point',
  'place',
  'item',
  'menu',
  'option',
  'modifier',
  'category',
  'type',
  'promo',
  'campaign',
  'file',
  'app',
  'device',
};

/// "bankAccountName", "bank_account_name", "X-Lang" → lower-case words.
List<String> _wordsOf(Object? key) => key
    .toString()
    .replaceAllMapped(
      RegExp('([a-z0-9])([A-Z])'),
      (m) => '${m[1]}_${m[2]}',
    )
    .toLowerCase()
    .split(RegExp('[^a-z0-9]+'))
    .where((w) => w.isNotEmpty)
    .toList();

/// Whether the value under [key] must not be logged: a credential (bearer
/// header, any token, password, OTP) or personal data (phone, national id,
/// licence, bank account, a person's name, an address).
bool isPrivateLogKey(Object? key) {
  final words = _wordsOf(key);
  if (words.isEmpty) return false;
  if (words.any(
    (w) =>
        _privateWholeWords.contains(w) ||
        _privateWords.any(w.startsWith) ||
        w.endsWith('token'),
  )) {
    return true;
  }
  if (words.contains('id') &&
      (words.contains('card') || words.contains('number'))) {
    return true;
  }
  if (words.last == 'number' && words.any((w) => w.startsWith('doc'))) {
    return true;
  }
  // name, name_th, first_name, customerName; not restaurant_name.
  final last = {'th', 'en'}.contains(words.last) && words.length > 1
      ? words.length - 2
      : words.length - 1;
  return words[last] == 'name' && !words.any(_thingNames.contains);
}

/// [data] with every private value masked, at any depth. Null, '' and
/// true/false stay: they say what the backend sent and name nobody. A JSON
/// text is read as JSON first.
Object? redactForLog(Object? data) {
  if (data is Map) {
    return {
      for (final e in data.entries)
        e.key: _isHarmless(e.value) || !isPrivateLogKey(e.key)
            ? redactForLog(e.value)
            : hiddenLogValue,
    };
  }
  if (data is List) return [for (final v in data) redactForLog(v)];
  if (data is String && RegExp(r'^\s*[\[{]').hasMatch(data)) {
    try {
      return redactForLog(jsonDecode(data));
    } on FormatException {
      return '(text, ${data.length} characters)';
    }
  }
  return data;
}

bool _isHarmless(Object? value) =>
    value == null || value is bool || value == '';
