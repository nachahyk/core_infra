import 'package:core_infra/core_infra.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  void expectPoint(String text, double lat, double lng) {
    final link = parseMapLink(text);
    expect(link?.hasPoint, isTrue, reason: text);
    expect(link!.latitude, closeTo(lat, 1e-6), reason: text);
    expect(link.longitude, closeTo(lng, 1e-6), reason: text);
  }

  test('plain coordinates', () {
    expectPoint('13.7563, 100.5018', 13.7563, 100.5018);
    expectPoint(' 13.7563,100.5018 ', 13.7563, 100.5018);
    expectPoint('13.7563 100.5018', 13.7563, 100.5018);
    expectPoint('(-33.8688, 151.2093)', -33.8688, 151.2093);
  });

  test('degrees, minutes and seconds', () {
    expectPoint('13°45\'22.7"N 100°30\'06.5"E', 13 + 45 / 60 + 22.7 / 3600, 100 + 30 / 60 + 6.5 / 3600);
  });

  test('full Google Maps links', () {
    // A place: its own !3d!4d wins over where the map was centred.
    expectPoint(
      'https://www.google.com/maps/place/Central+World/@13.7465,100.5370,17z/data=!3m1!4b1!4m6!3m5!1s0x0:0x0!8m2!3d13.7466!4d100.5393',
      13.7466,
      100.5393,
    );
    expectPoint('https://www.google.com/maps/@13.75,100.49,15z', 13.75, 100.49);
    expectPoint('https://maps.google.com/?q=13.7563,100.5018', 13.7563, 100.5018);
    expectPoint('https://www.google.com/maps/search/?api=1&query=13.7563%2C100.5018', 13.7563, 100.5018);
    expectPoint('https://www.google.com/maps/dir/?api=1&destination=13.7,100.5', 13.7, 100.5);
  });

  test('a link with only a place name', () {
    final link = parseMapLink('https://maps.google.com/?q=Central+World+Bangkok');
    expect(link?.hasPoint, isFalse);
    expect(link?.placeName, 'Central World Bangkok');
  });

  test('not a location', () {
    expect(parseMapLink('Sukhumvit 11'), isNull);
    expect(parseMapLink('123, 456'), isNull, reason: 'out of range');
    expect(parseMapLink('https://example.com/@13.7,100.5'), isNull, reason: 'not Google');
    expect(parseMapLink('https://maps.app.goo.gl/AbCd123'), isNull, reason: 'short links need the network');
  });

  test('short links', () {
    expect(isShortMapLink('https://maps.app.goo.gl/AbCd123'), isTrue);
    expect(isShortMapLink('https://goo.gl/maps/AbCd123'), isTrue);
    expect(isShortMapLink('https://www.google.com/maps/@13.75,100.49,15z'), isFalse);
  });
}
