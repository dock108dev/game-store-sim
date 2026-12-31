"""No Apple SDK, credentials, provisioning files or downloads required."""

from pathlib import Path
import plistlib
import tempfile
import unittest

from export_ios import check_built_app, check_preset, check_privacy, configure
import test_export_ios


class IOSPreflightTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.output = Path(temporary.name)

    def test_project_only_required_before_export(self):
        check_preset(Path(__file__).resolve().parents[1] / 'export_presets.cfg')
        preset = self.output / 'export_presets.cfg'
        preset.write_text('[preset.3]\nname="Shop iOS"\ncustom_features="shop_floor"\n'
                          '[preset.3.options]\napplication/export_project_only=false\n')
        with self.assertRaisesRegex(ValueError, 'project-only'):
            check_preset(preset)

    def test_release_rehearsal_repairs_both_actions(self):
        fixtures = test_export_ios.SchemeTests
        ref = ('<BuildableReference BuildableName="ReplayJunction.app" '
               'ReferencedContainer="container:ReplayJunction.xcodeproj"/>')
        scheme = fixtures.scheme.format(ref=ref).replace('Release', 'Debug')
        with self.assertRaisesRegex(ValueError, 'archive action'):
            configure(fixtures.project, scheme, 'org.example.shop', release=True)
        scheme = scheme.replace('</Scheme>', '<ArchiveAction buildConfiguration="Debug"/></Scheme>')
        project, xml = configure(fixtures.project, scheme, 'org.example.shop', release=True)
        self.assertEqual(xml.count(b'buildConfiguration="Release"'), 2)
        self.assertNotIn('YOURTEAMID', project)

    def test_empty_purpose_strings_removed_and_changed_permissions_flagged(self):
        app = self.output / 'ReplayJunction'
        app.mkdir()
        info = app / 'ReplayJunction-Info.plist'
        entitlements = app / 'ReplayJunction.entitlements'
        entitlements.write_bytes(plistlib.dumps({}))
        manifest = self.output / 'PrivacyInfo.xcprivacy'
        api = [{'NSPrivacyAccessedAPIType': 'NSPrivacyAccessedAPICategory' + category,
                'NSPrivacyAccessedAPITypeReasons': reasons} for category, reasons in [
                    ('FileTimestamp', ['C617.1']),
                    ('SystemBootTime', ['35F9.1']), ('DiskSpace', ['E174.1', '85F4.1'])]]
        baseline = {'NSPrivacyTracking': False, 'NSPrivacyAccessedAPITypes': api}
        project = 'PrivacyInfo.xcprivacy in Resources\n' * 2
        manifest.write_bytes(plistlib.dumps(baseline))
        info.write_bytes(plistlib.dumps({'NSCameraUsageDescription': '', 'CFBundleName': 'shop'}))
        check_privacy(self.output, project)
        self.assertEqual(plistlib.loads(info.read_bytes()), {'CFBundleName': 'shop'})
        built = self.output / 'Info.plist'
        built.write_bytes(plistlib.dumps({'CFBundleIdentifier': 'org.example.shop'}))
        check_built_app(self.output, 'org.example.shop')
        with self.assertRaisesRegex(ValueError, 'identity'):
            check_built_app(self.output, 'org.example.other')
        for key in ('NSLocalNetworkUsageDescription', 'NSMicrophoneUsageDescription~ipad',
                    'NSBonjourServices'):
            with self.subTest(key=key):
                built.write_bytes(plistlib.dumps({'CFBundleIdentifier': 'org.example.shop', key: ''}))
                with self.assertRaises(ValueError):
                    check_built_app(self.output, 'org.example.shop')
        for destination, change in [
                (manifest, {**baseline, 'NSPrivacyTracking': True}),
                (manifest, {**baseline, 'NSPrivacyAccessedAPITypes': api[1:]}),
                (manifest, {**baseline, 'NSPrivacyCollectedDataTypes': ['example']}),
                (entitlements, {'com.apple.developer.game-center': True}),
                (info, {'UIBackgroundModes': ['audio']}),
                (info, {'UIBackgroundModes-iphoneos': ['audio']}),
                (info, {'UIFileSharingEnabled~ipad': True}),
                (info, {'NSBonjourServices-iphoneos~ipad': []}),
                (info, {'NSBonjourServices': ['_dns._udp']}),
                (info, {'NSLocalNetworkUsageDescription': ''}),
                (info, {'NSLocalNetworkUsageDescription': 'Unexpected template purpose'}),
                (info, {'NSCameraUsageDescription': 'Scan products'})]:
            with self.subTest(change=change):
                before = destination.read_bytes()
                destination.write_bytes(plistlib.dumps(change))
                with self.assertRaises(ValueError):
                    check_privacy(self.output, project)
                self.assertEqual(plistlib.loads(destination.read_bytes()), change)
                destination.write_bytes(before)
