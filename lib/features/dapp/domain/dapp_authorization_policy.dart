import '../../../core/i18n/app_localizations.dart';

enum DappAuthorizationPolicy {
  askEveryTime,
  alwaysAllow,
  alwaysDeny;

  String get persistedValue {
    switch (this) {
      case DappAuthorizationPolicy.askEveryTime:
        return 'ask';
      case DappAuthorizationPolicy.alwaysAllow:
        return 'allow';
      case DappAuthorizationPolicy.alwaysDeny:
        return 'deny';
    }
  }

  String get label {
    switch (this) {
      case DappAuthorizationPolicy.askEveryTime:
        return 'ask_every_time';
      case DappAuthorizationPolicy.alwaysAllow:
        return 'always_allow';
      case DappAuthorizationPolicy.alwaysDeny:
        return 'always_deny';
    }
  }

  String localizedLabel(AppStrings appStrings) {
    switch (this) {
      case DappAuthorizationPolicy.askEveryTime:
        return appStrings.t('dapp_authorization_policy_ask_every_time');
      case DappAuthorizationPolicy.alwaysAllow:
        return appStrings.t('dapp_authorization_policy_always_allow');
      case DappAuthorizationPolicy.alwaysDeny:
        return appStrings.t('dapp_authorization_policy_always_deny');
    }
  }

  static DappAuthorizationPolicy fromPersisted(String? value) {
    switch (value?.trim().toLowerCase()) {
      case 'allow':
        return DappAuthorizationPolicy.alwaysAllow;
      case 'deny':
        return DappAuthorizationPolicy.alwaysDeny;
      case 'ask':
      default:
        return DappAuthorizationPolicy.askEveryTime;
    }
  }
}
