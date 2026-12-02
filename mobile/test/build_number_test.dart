import 'package:flutter_test/flutter_test.dart';
import 'package:mockgps/features/config/app_config.dart';

void main() {
  test('split-per-abi versionCode is reduced to the pubspec build number', () {
    expect(appBuildNumber('2003'), 3); // arm64-v8a
    expect(appBuildNumber('1003'), 3); // armeabi-v7a
    expect(appBuildNumber('4003'), 3); // x86_64
    expect(appBuildNumber('3'), 3); // universal APK / iOS
    expect(appBuildNumber('not-a-number'), 1);
  });
}
