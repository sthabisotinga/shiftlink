import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/models.dart';

/// Opens the dialler, mail app or maps, and tells the officer when the device
/// cannot (for example a simulator without a phone app).
abstract final class Launcher {
  static Future<void> call(BuildContext context, String phone) =>
      _open(context, Uri(scheme: 'tel', path: phone.replaceAll(' ', '')), 'Calling isn\'t available on this device. Dial $phone.');

  static Future<void> email(BuildContext context, String address) =>
      _open(context, Uri(scheme: 'mailto', path: address), 'No mail app is set up. Email $address.');

  static Future<void> directions(BuildContext context, Site site) => _open(
        context,
        Uri.https('www.google.com', '/maps/dir/', {'api': '1', 'destination': '${site.latitude},${site.longitude}'}),
        'Could not open maps. The site is at ${site.address}.',
      );

  /// Opens a document (e.g. a payslip PDF) in the phone's browser or PDF viewer.
  static Future<void> document(BuildContext context, String url) =>
      _open(context, Uri.parse(url), 'Could not open the document. Try again with a connection.');

  static Future<void> _open(BuildContext context, Uri uri, String fallback) async {
    final messenger = ScaffoldMessenger.of(context);
    var ok = false;
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Exception {
      ok = false;
    }
    if (!ok) messenger.showSnackBar(SnackBar(content: Text(fallback)));
  }
}
