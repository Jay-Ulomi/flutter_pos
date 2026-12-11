import 'package:flutter_pos/presentation/blocs/app_settings/app_settings_cubit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Changing the default symbol only reached installs that had never saved a
/// setting. Every till in the field had `TZS` written down, so the app said one
/// thing and the receipts, the web till and the landing page said another.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const key = 'app_settings.currency_symbol';

  Future<String?> symbolAfterLoad(Map<String, Object> saved) async {
    SharedPreferences.setMockInitialValues(saved);
    await AppSettingsCubit().load();
    return (await SharedPreferences.getInstance()).getString(key);
  }

  test('a till that saved the ISO code moves to the symbol', () async {
    expect(await symbolAfterLoad({key: 'TZS'}), 'TSh');
  });

  test('a shop billing in another currency is left alone', () async {
    expect(await symbolAfterLoad({key: 'KES'}), 'KES');
  });

  test('a shop that sets the ISO code back keeps it', () async {
    SharedPreferences.setMockInitialValues({key: 'TZS'});
    await AppSettingsCubit().load();

    // The shop deliberately chooses the ISO code again.
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, 'TZS');

    // A second launch must not overrule them: this happens once per device.
    await AppSettingsCubit().load();
    expect(prefs.getString(key), 'TZS');
  });
}
