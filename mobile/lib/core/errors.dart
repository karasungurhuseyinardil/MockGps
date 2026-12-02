import 'package:supabase_flutter/supabase_flutter.dart';

import '../l10n/gen/app_localizations.dart';
import 'network/api_client.dart';

// Server-side limits (backend: FavoriteService / RouteService / CategoryService). Shown in messages only.
const _maxFavorites = 1000;
const _maxRoutes = 200;
const _maxCategories = 50;

/// Turns any error into a user-friendly sentence in the app's language.
/// Server and Supabase messages are English, so they are never shown as-is: known codes map to
/// translated text, anything else falls back to a translated generic message.
String describeError(AppLocalizations l, Object error) {
  if (error is ApiException) return describeApiError(l, error);
  if (error is AuthException) return describeAuthError(l, error);
  return l.errorGeneric;
}

String describeApiError(AppLocalizations l, ApiException error) {
  switch (error.code) {
    case 'network':
      return l.errorNetwork;
    case 'account_disabled':
      return l.errorAccountDisabled;
    case 'rate_limited':
      return l.errorRateLimited;
    case 'geocoding_disabled':
      return l.errorGeocodingDisabled;
    case 'unauthorized' || 'account_not_found':
      return l.errorSessionExpired;
    case 'maintenance':
      return l.maintenanceBody;
    case 'validation_error' || 'bad_request' || 'invalid_value' || 'invalid_setting_value':
      return l.errorValidation;
    case 'not_found' || 'invalid_reference' || 'invalid_category':
      return l.errorNotFound;
    case 'duplicate':
      return l.errorDuplicate;
    case 'forbidden':
      return l.errorForbidden;
    case 'favorite_limit':
      return l.errorFavoriteLimit(_maxFavorites);
    case 'route_limit':
      return l.errorRouteLimit(_maxRoutes);
    case 'category_limit':
      return l.errorCategoryLimit(_maxCategories);
    case 'category_exists':
      return l.errorCategoryExists;
    case 'avatar_invalid_type':
      return l.errorAvatarType;
    case 'avatar_too_large':
      return l.errorAvatarSize;
    case 'history_sync_disabled':
      return l.errorHistorySyncOff;
  }
  if (error.status == 401) return l.errorSessionExpired;
  if (error.status == 403) return l.errorForbidden;
  if (error.status == 429) return l.errorRateLimited;
  if (error.status >= 500 || error.status == 0) return l.errorServer;
  return l.errorGeneric;
}

String describeAuthError(AppLocalizations l, AuthException e) {
  final code = e.code ?? '';
  final msg = e.message.toLowerCase();
  if (e is AuthRetryableFetchException) return l.errorNetwork;
  if (code == 'invalid_credentials' || msg.contains('invalid login')) return l.authInvalidCredentials;
  if (code == 'email_not_confirmed' || msg.contains('not confirmed')) return l.authEmailNotConfirmed;
  if (code == 'user_already_exists' || code == 'email_exists' || msg.contains('already registered')) return l.authUserExists;
  if (code == 'same_password' || msg.contains('different from the old password')) return l.authSamePassword;
  if (code == 'weak_password' || msg.contains('password should')) return l.authPasswordRule;
  if (code == 'email_address_invalid' || code == 'validation_failed' && msg.contains('email')) return l.authInvalidEmail;
  if (code == 'otp_expired' || code == 'flow_state_expired' || code == 'flow_state_not_found' || code == 'bad_code_verifier') {
    return l.authLinkExpired;
  }
  if (code == 'signup_disabled' || code == 'email_provider_disabled') return l.authSignupDisabled;
  if (code == 'user_banned') return l.errorAccountDisabled;
  if (code == 'session_not_found' || code == 'session_expired' || code.startsWith('refresh_token') || code == 'reauthentication_needed') {
    return l.errorSessionExpired;
  }
  if (code.contains('rate_limit') || e.statusCode == '429') return l.authRateLimited;
  if ((int.tryParse(e.statusCode ?? '') ?? 0) >= 500) return l.errorServer;
  return l.errorGeneric;
}
