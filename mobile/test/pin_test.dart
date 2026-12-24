import 'package:flutter_test/flutter_test.dart';

import 'package:aeris_expense/widgets/pin_pad.dart';

void main() {
  test('pinProblem blocks repeats, runs and wrong lengths', () {
    expect(pinProblem('111111'), isNotNull);
    expect(pinProblem('123456'), isNotNull);
    expect(pinProblem('654321'), isNotNull);
    expect(pinProblem('12345'), isNotNull);
    expect(pinProblem('481926'), isNull);
  });

  test('secretKindOf tells a PIN from a passphrase', () {
    expect(secretKindOf('481926'), 'pin');
    expect(secretKindOf('4819267'), 'passphrase');
    expect(secretKindOf('blue-Sky-42'), 'passphrase');
  });

  test('vaultSecretProblem accepts a good PIN or a good passphrase', () {
    expect(vaultSecretProblem('481926'), isNull);
    expect(vaultSecretProblem('222222'), isNotNull);
    expect(vaultSecretProblem('short1'), isNotNull);
    expect(vaultSecretProblem('longer-pass-42'), isNull);
  });
}
