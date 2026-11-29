/// Deep-link parsing for the EasyFleet trip links.
///
/// Both the legacy native path `/trip/{tripId}` and the Flutter route path
/// `/trips/{tripId}` are accepted so links keep working during migration.
abstract final class DeepLinks {
  static const legacyTripPathPrefix = '/trip/';
  static const tripPathPrefix = '/trips/';

  static final RegExp _tripPath = RegExp(
    r'^/(?:trip|trips)/([^/]+)/?$',
    caseSensitive: false,
  );

  /// Returns the trip id when [uri] is an EasyFleet trip deep link.
  static String? tripIdFromUri(Uri uri) {
    final match = _tripPath.firstMatch(uri.path);
    if (match == null) return null;
    final host = uri.host.toLowerCase();
    if (host != 'app.easyfleet.in' && host != 'localhost') return null;
    return Uri.decodeComponent(match.group(1)!);
  }
}
