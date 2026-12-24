import 'package:url_launcher/url_launcher.dart';

/// Opens the phone dialer, SMS app, email client and Google Maps.
abstract final class Launcher {
  static Future<bool> call(String phone) =>
      _launch(Uri(scheme: 'tel', path: _clean(phone)));

  static Future<bool> sms(String phone, {String? body}) => _launch(
    Uri(
      scheme: 'sms',
      path: _clean(phone),
      queryParameters: body == null ? null : {'body': body},
    ),
  );

  static Future<bool> email(String to, {String? subject}) => _launch(
    Uri(
      scheme: 'mailto',
      path: to,
      queryParameters: subject == null ? null : {'subject': subject},
    ),
  );

  /// Turn-by-turn directions in Google Maps (falls back to the browser).
  static Future<bool> directions(double lat, double lng) => _launch(
    Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': '$lat,$lng',
      'travelmode': 'driving',
    }),
  );

  static String _clean(String phone) => phone.replaceAll(RegExp(r'[^\d+]'), '');

  static Future<bool> _launch(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}
