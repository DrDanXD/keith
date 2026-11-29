import 'package:flutter_test/flutter_test.dart';

import 'package:butterflies/models/person.dart';

void main() {
  test('inner circle never gets a reminder', () {
    final p = Person(name: 'Sam', ring: 0);
    expect(p.isDue, isFalse);
  });

  test('a monthly person with no contact is due', () {
    final p = Person(name: 'Viji', ring: 1);
    expect(p.isDue, isTrue);
  });
}
