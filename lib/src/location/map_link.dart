import 'package:dio/dio.dart';

/// What a pasted Google Maps link (or bare coordinates) points at: an exact
/// [latitude]/[longitude], or only a [placeName] to look up by search when
/// the link carries no coordinates (e.g. `?q=Central+World`).
class MapLink {
  const MapLink.point(double this.latitude, double this.longitude) : placeName = null;
  const MapLink.place(String this.placeName) : latitude = null, longitude = null;

  final double? latitude;
  final double? longitude;
  final String? placeName;

  bool get hasPoint => latitude != null && longitude != null;
}

final _number = r'(-?\d{1,3}(?:\.\d+)?)';

/// "13.7563, 100.5018", "13.7563 100.5018", "(13.7563,100.5018)".
final _plainCoordinates = RegExp('^\\(?\\s*$_number\\s*[, ]\\s*$_number\\s*\\)?\$');

/// 13°45'22.7"N 100°30'06.5"E — Google Maps' other way of showing a dropped pin.
final _dms = RegExp(
  r'''(\d{1,3})°\s*(\d{1,2})['′]\s*(\d{1,2}(?:\.\d+)?)["″]?\s*([NS])[\s,]+(\d{1,3})°\s*(\d{1,2})['′]\s*(\d{1,2}(?:\.\d+)?)["″]?\s*([EW])''',
  caseSensitive: false,
);

/// `!3d<lat>!4d<lng>`: the place itself in a /maps/place/ link.
final _placeData = RegExp(r'!3d(-?\d+(?:\.\d+)?)!4d(-?\d+(?:\.\d+)?)');

/// `@<lat>,<lng>,<zoom>z`: where the map was centred.
final _camera = RegExp(r'@(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)');

/// `/maps/place/<name>/`.
final _placePath = RegExp(r'/maps/place/([^/@?]+)');

const _coordinateParams = ['q', 'query', 'll', 'destination', 'daddr', 'center', 'sll'];

bool _valid(double lat, double lng) => lat.abs() <= 90 && lng.abs() <= 180 && !(lat == 0 && lng == 0);

MapLink? _pointOf(String? lat, String? lng) {
  final a = double.tryParse(lat ?? ''), b = double.tryParse(lng ?? '');
  if (a == null || b == null || !_valid(a, b)) return null;
  return MapLink.point(a, b);
}

/// Reads coordinates or a full Google Maps link without going online.
/// Returns null for anything else, including short links (see
/// [isShortMapLink] and [readMapLink]).
MapLink? parseMapLink(String text) {
  final input = text.trim();
  if (input.isEmpty) return null;

  final plain = _plainCoordinates.firstMatch(input);
  if (plain != null) return _pointOf(plain.group(1), plain.group(2));

  final dms = _dms.firstMatch(input);
  if (dms != null) {
    double part(int deg, int min, int sec, int hemi, String negative) {
      final value =
          double.parse(dms.group(deg)!) + double.parse(dms.group(min)!) / 60 + double.parse(dms.group(sec)!) / 3600;
      return dms.group(hemi)!.toUpperCase() == negative ? -value : value;
    }

    final lat = part(1, 2, 3, 4, 'S'), lng = part(5, 6, 7, 8, 'W');
    return _valid(lat, lng) ? MapLink.point(lat, lng) : null;
  }

  final uri = Uri.tryParse(input);
  if (uri == null || !uri.hasScheme || !uri.host.contains('google')) return null;
  final decoded = Uri.decodeFull(input);

  final place = _placeData.firstMatch(decoded);
  if (place != null) {
    final point = _pointOf(place.group(1), place.group(2));
    if (point != null) return point;
  }

  for (final key in _coordinateParams) {
    final value = uri.queryParameters[key];
    if (value == null) continue;
    final match = _plainCoordinates.firstMatch(value.trim());
    if (match != null) {
      final point = _pointOf(match.group(1), match.group(2));
      if (point != null) return point;
    }
  }

  final camera = _camera.firstMatch(decoded);
  if (camera != null) {
    final point = _pointOf(camera.group(1), camera.group(2));
    if (point != null) return point;
  }

  final name = _placePath.firstMatch(uri.path)?.group(1) ?? uri.queryParameters['q'] ?? uri.queryParameters['query'];
  if (name != null && name.trim().isNotEmpty) {
    return MapLink.place(Uri.decodeComponent(name.replaceAll('+', ' ')).trim());
  }
  return null;
}

/// A shortened share link (maps.app.goo.gl/…, goo.gl/maps/…) that has to be
/// opened to find out where it goes.
bool isShortMapLink(String text) {
  final uri = Uri.tryParse(text.trim());
  if (uri == null || !uri.hasScheme) return false;
  return uri.host == 'maps.app.goo.gl' || (uri.host == 'goo.gl' && uri.path.startsWith('/maps'));
}

/// Like [parseMapLink], but also follows a short share link to the full one.
/// That needs the network and fails in a browser, which won't let a web page
/// read where another site redirects; then this returns null.
Future<MapLink?> readMapLink(String text, {Dio? dio}) async {
  final direct = parseMapLink(text);
  if (direct != null || !isShortMapLink(text)) return direct;
  try {
    final client = dio ?? Dio();
    final response = await client.get<String>(
      text.trim(),
      options: Options(
        followRedirects: true,
        maxRedirects: 8,
        responseType: ResponseType.plain,
        validateStatus: (_) => true,
      ),
    );
    final candidates = [
      response.realUri.toString(),
      for (final redirect in response.redirects) redirect.location.toString(),
      ...?response.headers['location'],
    ];
    MapLink? placeOnly;
    for (final url in candidates) {
      final link = parseMapLink(url);
      if (link == null) continue;
      if (link.hasPoint) return link;
      placeOnly ??= link;
    }
    return placeOnly;
  } catch (_) {
    return null;
  }
}
