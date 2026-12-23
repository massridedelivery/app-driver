import 'package:shared_preferences/shared_preferences.dart';

/// When the driver reported the customer missing, kept on the phone: the
/// backend doesn't tell, and reporting again after a restart would start the
/// customer's wait over. One order at a time.
class NoShowStore {
  const NoShowStore();

  static const _key = 'food_no_show';

  Future<DateTime?> read(String orderId) async {
    try {
      final saved = (await SharedPreferences.getInstance()).getStringList(_key);
      if (saved == null || saved.length != 2 || saved.first != orderId) {
        return null;
      }
      return DateTime.tryParse(saved.last)?.toLocal();
    } catch (_) {
      return null;
    }
  }

  Future<void> save(String orderId, DateTime at) async {
    try {
      await (await SharedPreferences.getInstance()).setStringList(_key, [
        orderId,
        at.toUtc().toIso8601String(),
      ]);
    } catch (_) {
      // Still kept in memory by the screen.
    }
  }

  Future<void> clear() async {
    try {
      await (await SharedPreferences.getInstance()).remove(_key);
    } catch (_) {}
  }
}
