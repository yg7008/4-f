import 'package:flutter_test/flutter_test.dart';
import 'package:focus/services/windows_update_service.dart';

void main() {
  group('WindowsUpdateService.compareVersions', () {
    test('normalizes prefixes and build suffixes', () {
      expect(WindowsUpdateService.normalizeVersion('v3.1.0'), '3.1.0');
      expect(WindowsUpdateService.normalizeVersion('windows-3.2.0'), '3.2.0');
      expect(WindowsUpdateService.normalizeVersion('3.1.0+1'), '3.1.0');
    });

    test('compares semver correctly', () {
      expect(WindowsUpdateService.compareVersions('3.2.0', '3.1.0'), greaterThan(0));
      expect(WindowsUpdateService.compareVersions('v3.1.0', '3.1.0+1'), 0);
      expect(WindowsUpdateService.compareVersions('3.10.0', '3.2.0'), greaterThan(0));
      expect(WindowsUpdateService.compareVersions('3.0.9', '3.1.0'), lessThan(0));
    });
  });

  group('WindowsUpdateService.parseSha256Text', () {
    test('extracts 64-char sha256 hex digest', () {
      const hash =
          'a3f5c8e2b1d409876543210fedcba9876543210abcdef0123456789abcdef012';
      expect(
        WindowsUpdateService.parseSha256Text('$hash  Focus-windows-3.2.0-x64-setup.exe\n'),
        hash,
      );
      expect(WindowsUpdateService.parseSha256Text('invalid'), isNull);
    });
  });

  group('WindowsUpdateService.pickLatestWindowsRelease', () {
    test('ignores android/linux/draft/prerelease and picks latest windows release', () {
      final releases = <Map<String, dynamic>>[
        {
          'tag_name': 'android-3.9.0',
          'draft': false,
          'prerelease': false,
          'assets': [
            {
              'name': 'Focus-android-3.9.0-universal.apk',
              'browser_download_url': 'https://example.com/a.apk',
            },
          ],
        },
        {
          'tag_name': 'v3.3.0',
          'draft': true,
          'prerelease': false,
          'assets': [
            {
              'name': 'Focus-windows-3.3.0-x64-setup.exe',
              'browser_download_url': 'https://example.com/draft.exe',
            },
          ],
        },
        {
          'tag_name': 'v3.1.0',
          'name': 'Focus Windows v3.1.0',
          'body': 'Old release',
          'html_url': 'https://github.com/yg7008/4-f/releases/tag/v3.1.0',
          'draft': false,
          'prerelease': false,
          'assets': [
            {
              'name': 'Focus-windows-3.1.0-x64-setup.exe',
              'browser_download_url': 'https://example.com/3.1.0.exe',
            },
          ],
        },
        {
          'tag_name': 'v3.2.0',
          'name': 'Focus Windows v3.2.0',
          'body': 'New updater!',
          'html_url': 'https://github.com/yg7008/4-f/releases/tag/v3.2.0',
          'draft': false,
          'prerelease': false,
          'assets': [
            {
              'name': 'Focus-windows-3.2.0-x64-setup.exe',
              'browser_download_url': 'https://example.com/3.2.0.exe',
            },
            {
              'name': 'Focus-windows-3.2.0-x64-setup.exe.sha256',
              'browser_download_url': 'https://example.com/3.2.0.exe.sha256',
            },
            {
              'name': 'Focus-windows-3.2.0-x64-portable.zip',
              'browser_download_url': 'https://example.com/3.2.0.zip',
            },
          ],
        },
      ];

      final picked = WindowsUpdateService.pickLatestWindowsRelease(releases);
      expect(picked, isNotNull);
      expect(picked!.version, '3.2.0');
      expect(picked.canOneClickInstall, isTrue);
      expect(picked.installerUrl, 'https://example.com/3.2.0.exe');
      expect(picked.installerSha256Url, 'https://example.com/3.2.0.exe.sha256');
      expect(picked.portableUrl, 'https://example.com/3.2.0.zip');
    });
  });
}
