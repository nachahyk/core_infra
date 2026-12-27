import 'package:url_launcher/url_launcher.dart';

/// The Google Maps link for a point: opens the Google Maps app on a phone
/// that has it, otherwise Google Maps in the browser. Google's documented,
/// key-free "Maps URLs" format.
Uri googleMapsUri(double latitude, double longitude) =>
    Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': '$latitude,$longitude'});

/// Opens Google Maps (the app, or the website) at the given coordinates.
Future<void> openLocationInMap(double latitude, double longitude) =>
    launchUrl(googleMapsUri(latitude, longitude), mode: LaunchMode.externalApplication);
