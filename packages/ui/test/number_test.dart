import 'package:easyfleet_ui/easyfleet_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only finite positive amounts are accepted', () {
    for (final text in ['NaN', 'Infinity', '-Infinity', '1e999']) {
      expect(optionalNumberValidator(text), isNotNull, reason: text);
      expect(positiveNumberValidator(text), isNotNull, reason: text);
      expect(
        positiveNumberValidator(text, allowZero: true),
        isNotNull,
        reason: text,
      );
    }
    expect(positiveNumberValidator('0', allowZero: true), isNull);
    expect(positiveNumberValidator('0'), isNotNull);
    expect(positiveNumberValidator('12.50'), isNull);
  });
}
