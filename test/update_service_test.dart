import 'package:flutter_test/flutter_test.dart';
import 'package:swara/services/update_service.dart';

// Guard: an update is only offered when the APK can be verified and fetched
// from GitHub. A missing digest or a foreign download host must fail closed.
void main() {
  const digest =
      'sha256:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';
  const normalizedDigest = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'
      'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

  Map<String, Object?> asset(String name,
          {String? url,
          String? assetDigest = digest,
          int? size = 1234}) =>
      <String, Object?>{
        'name': name,
        'browser_download_url': url ??
            'https://github.com/nekonaru/swara/releases/download/v8.9.2/$name',
        'digest': assetDigest,
        'size': size,
      };

  test('only https GitHub hosts are allowed', () {
    expect(
        UpdateService.isAllowedDownloadUrl(
            'https://github.com/nekonaru/swara/releases/download/v1/app.apk'),
        isTrue);
    expect(
        UpdateService.isAllowedDownloadUrl(
            'https://objects.githubusercontent.com/some/blob?x=1'),
        isTrue);
    expect(
        UpdateService.isAllowedDownloadUrl(
            'https://release-assets.githubusercontent.com/some/blob'),
        isTrue);
    expect(UpdateService.isAllowedDownloadUrl('http://github.com/app.apk'),
        isFalse, reason: 'plain http is never acceptable');
    expect(UpdateService.isAllowedDownloadUrl('https://evil.com/app.apk'),
        isFalse);
    expect(
        UpdateService.isAllowedDownloadUrl(
            'https://github.com.evil.com/app.apk'),
        isFalse,
        reason: 'a lookalike host is not github.com');
    expect(
        UpdateService.isAllowedDownloadUrl(
            'https://evil.githubusercontent.com/app.apk'),
        isFalse);
    expect(UpdateService.isAllowedDownloadUrl(''), isFalse);
    expect(UpdateService.isAllowedDownloadUrl('not a url'), isFalse);
  });

  test('an asset without a valid SHA-256 digest is never picked', () {
    const arm64 = ['arm64-v8a'];
    expect(
        UpdateService.pickApkAsset(
            [asset('app-arm64-v8a-release.apk', assetDigest: null)], arm64),
        isNull,
        reason: 'no digest means the APK cannot be verified');
    expect(
        UpdateService.pickApkAsset(
            [
              asset('app-arm64-v8a-release.apk',
                  assetDigest: 'md5:abc')
            ],
            arm64),
        isNull);
    expect(
        UpdateService.pickApkAsset(
            [
              asset('app-arm64-v8a-release.apk',
                  assetDigest: 'sha256:not-hex')
            ],
            arm64),
        isNull);
  });

  test('an asset from a foreign host is never picked', () {
    expect(
        UpdateService.pickApkAsset(
            [
              asset('app-arm64-v8a-release.apk',
                  url: 'https://evil.com/app-arm64-v8a-release.apk')
            ],
            const ['arm64-v8a']),
        isNull);
  });

  test('the matching ABI split is picked with a normalized digest', () {
    final picked = UpdateService.pickApkAsset([
      asset('app-armeabi-v7a-release.apk',
          url:
              'https://github.com/nekonaru/swara/releases/download/v8.9.2/app-armeabi-v7a-release.apk'),
      asset('app-arm64-v8a-release.apk'),
      asset('app-x86_64-release.apk',
          url:
              'https://github.com/nekonaru/swara/releases/download/v8.9.2/app-x86_64-release.apk'),
    ], const ['arm64-v8a']);
    expect(picked, isNotNull);
    expect(picked!.$1, endsWith('app-arm64-v8a-release.apk'));
    expect(picked.$2, normalizedDigest);
    expect(picked.$3, 1234);
  });

  test('a missing ABI split is not replaced by another ABI', () {
    final assets = [
      asset('app-arm64-v8a-release.apk'),
      asset('app-x86_64-release.apk'),
    ];
    expect(UpdateService.pickApkAsset(assets, const ['armeabi-v7a']), isNull);
    expect(UpdateService.pickApkAsset(assets, const ['x86']), isNull);
  });

  test('x86_64 and 32-bit devices get their own split', () {
    final assets = [
      asset('app-armeabi-v7a-release.apk'),
      asset('app-arm64-v8a-release.apk'),
      asset('app-x86_64-release.apk'),
    ];
    expect(UpdateService.pickApkAsset(assets, const ['x86_64'])!.$1,
        endsWith('app-x86_64-release.apk'));
    expect(UpdateService.pickApkAsset(assets, const ['armeabi-v7a'])!.$1,
        endsWith('app-armeabi-v7a-release.apk'));
    expect(UpdateService.pickApkAsset(assets, const []), isNull,
        reason: 'without an ABI report, fail closed');
  });
}
