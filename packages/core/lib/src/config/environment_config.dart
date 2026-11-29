import 'package:flutter_riverpod/flutter_riverpod.dart';

const String _defaultStorageBucket = 'easyfleet-private-documents';
const String _defaultDeepLinkHost = 'app.easyfleet.in';
const String _fallbackPlayStoreUrl =
    'https://play.google.com/store/apps/details?id=com.easyfleet.transporter';

/// Build-time configuration shared by both EasyFleet apps.
///
/// Values are injected with `--dart-define`, never committed to source control.
/// Every value is validated before the object exists, so a misconfigured build
/// fails closed before `Supabase.initialize` is reached. Secrets are never
/// printed by [toString].
class EnvironmentConfig {
  const EnvironmentConfig._({
    required this.flavor,
    required this.supabaseUrl,
    required this.supabaseAnonKey,
    required this.storageBucket,
    required this.deepLinkHost,
    required this.playStoreUrl,
  });

  /// Validating constructor. Prefer [fromEnvironment] in apps and [forTest] in
  /// unit tests that cannot provide dart-defines.
  factory EnvironmentConfig({
    required AppFlavor flavor,
    required String supabaseUrl,
    required String supabaseAnonKey,
    String storageBucket = _defaultStorageBucket,
    String deepLinkHost = _defaultDeepLinkHost,
    String? playStoreUrl,
  }) {
    final url = _requireHttpsUrl('SUPABASE_URL', supabaseUrl);
    final key = supabaseAnonKey.trim();
    if (key.isEmpty) {
      throw const FormatException(
        'SUPABASE_ANON_KEY must be a non-empty publishable/anon key',
      );
    }
    final bucket = storageBucket.trim();
    if (bucket.isEmpty ||
        !RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]*$').hasMatch(bucket)) {
      throw FormatException(
        'SUPABASE_STORAGE_BUCKET "$bucket" is not a valid storage bucket name',
      );
    }
    final host = _requireHost('DEEP_LINK_HOST', deepLinkHost);

    final store = playStoreUrl == null || playStoreUrl.trim().isEmpty
        ? _fallbackPlayStoreUrl
        : _requireHttpsUrl('PLAY_STORE_URL', playStoreUrl);
    if (Uri.parse(store).host.toLowerCase() != 'play.google.com') {
      throw const FormatException(
        'PLAY_STORE_URL must point to play.google.com',
      );
    }

    return EnvironmentConfig._(
      flavor: flavor,
      supabaseUrl: url,
      supabaseAnonKey: key,
      storageBucket: bucket,
      deepLinkHost: host,
      playStoreUrl: store,
    );
  }

  /// Resolved from explicit `--dart-define` values. There is deliberately no
  /// production default: a missing flavor or URL is a configuration error.
  factory EnvironmentConfig.fromEnvironment() {
    final flavorName = const String.fromEnvironment('APP_FLAVOR');
    if (flavorName.trim().isEmpty) {
      throw const FormatException(
        'APP_FLAVOR must be explicitly set to dev, staging or prod',
      );
    }
    final flavor = AppFlavorX.fromName(flavorName.trim());
    if (flavor == null) {
      throw FormatException(
        'Unsupported APP_FLAVOR "$flavorName"; expected dev, staging or prod',
      );
    }

    return EnvironmentConfig(
      flavor: flavor,
      supabaseUrl: const String.fromEnvironment('SUPABASE_URL'),
      supabaseAnonKey: const String.fromEnvironment('SUPABASE_ANON_KEY'),
      storageBucket: const String.fromEnvironment(
        'SUPABASE_STORAGE_BUCKET',
        defaultValue: _defaultStorageBucket,
      ),
      deepLinkHost: const String.fromEnvironment(
        'DEEP_LINK_HOST',
        defaultValue: _defaultDeepLinkHost,
      ),
      playStoreUrl: const String.fromEnvironment('PLAY_STORE_URL'),
    );
  }

  /// Constructs a fully validated config for tests without dart-defines.
  factory EnvironmentConfig.forTest({
    AppFlavor flavor = AppFlavor.dev,
    String supabaseUrl = 'https://example.supabase.co',
    String supabaseAnonKey = 'test-anon-key',
    String storageBucket = _defaultStorageBucket,
    String deepLinkHost = _defaultDeepLinkHost,
    String? playStoreUrl,
  }) {
    return EnvironmentConfig(
      flavor: flavor,
      supabaseUrl: supabaseUrl,
      supabaseAnonKey: supabaseAnonKey,
      storageBucket: storageBucket,
      deepLinkHost: deepLinkHost,
      playStoreUrl: playStoreUrl,
    );
  }

  static final EnvironmentConfig instance = EnvironmentConfig.fromEnvironment();

  final AppFlavor flavor;
  final String supabaseUrl;
  final String supabaseAnonKey;
  final String storageBucket;
  final String deepLinkHost;
  final String playStoreUrl;

  bool get isProduction => flavor == AppFlavor.prod;

  /// Never includes the anon key or any other credential.
  @override
  String toString() => 'EnvironmentConfig($flavor, $supabaseUrl)';

  static String _requireHttpsUrl(String name, String raw) {
    final value = raw.trim();
    if (value.isEmpty) {
      throw FormatException('$name must be set to an https URL');
    }
    final uri = Uri.tryParse(value);
    if (uri == null ||
        uri.scheme.toLowerCase() != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      throw FormatException(
        '$name must be a valid https URL without credentials',
      );
    }
    return value;
  }

  static String _requireHost(String name, String raw) {
    final value = raw.trim();
    final uri = value.isEmpty ? null : Uri.tryParse('https://$value');
    if (uri == null ||
        uri.host.isEmpty ||
        uri.host != value.toLowerCase() ||
        uri.path.isNotEmpty ||
        uri.userInfo.isNotEmpty ||
        value.contains(RegExp(r'\s'))) {
      throw FormatException('$name "$value" is not a valid hostname');
    }
    return value;
  }
}

enum AppFlavor { dev, staging, prod }

extension AppFlavorX on AppFlavor {
  static AppFlavor? fromName(String name) {
    for (final value in AppFlavor.values) {
      if (value.name == name.toLowerCase()) return value;
    }
    return null;
  }
}

/// Provider used throughout the app tree.
final environmentProvider = Provider<EnvironmentConfig>(
  (ref) => EnvironmentConfig.instance,
);

/// Version gates are build-time constants so no network call is needed before
/// the first render. CI can raise the floor with
/// `--dart-define=MINIMUM_APP_VERSION=x.y.z` without touching source.
final currentAppVersionProvider = Provider<String>(
  (ref) => const String.fromEnvironment('APP_VERSION', defaultValue: '1.0.0'),
);

final minimumSupportedVersionProvider = Provider<String>(
  (ref) => const String.fromEnvironment(
    'MINIMUM_APP_VERSION',
    defaultValue: '1.0.0',
  ),
);
