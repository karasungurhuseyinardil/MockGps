import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockgps/core/errors.dart';
import 'package:mockgps/core/network/api_client.dart';
import 'package:mockgps/l10n/gen/app_localizations.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  final tr = lookupAppLocalizations(const Locale('tr'));
  final en = lookupAppLocalizations(const Locale('en'));

  test('Supabase same-password error is translated', () {
    const e = AuthApiException('New password should be different from the old password.', statusCode: '422', code: 'same_password');
    expect(describeError(tr, e), tr.authSamePassword);
    expect(describeError(en, e), en.authSamePassword);
  });

  test('unknown Supabase error never shows the English server text', () {
    const e = AuthApiException('Some new English message from Supabase', statusCode: '400', code: 'brand_new_code');
    expect(describeError(tr, e), tr.errorGeneric);
  });

  test('API business codes map to translated text, including limits', () {
    expect(describeError(tr, ApiException(status: 422, code: 'favorite_limit', message: 'You can save up to 1000 favorites.')),
        tr.errorFavoriteLimit(1000));
    expect(describeError(tr, ApiException(status: 409, code: 'category_exists', message: 'A category with this name already exists.')),
        tr.errorCategoryExists);
  });

  test('unknown API 4xx falls back to a translated generic message', () {
    expect(describeError(tr, ApiException(status: 422, code: 'something_new', message: 'English detail')), tr.errorGeneric);
    expect(describeError(tr, ApiException(status: 503, code: 'whatever', message: 'English detail')), tr.errorServer);
  });
}
