import unittest
import xml.etree.ElementTree as ET

from export_ios import configure


class SchemeTests(unittest.TestCase):
    target = '123456789ABCDEF012345678'
    project = (
        target + ' /* ReplayJunction */ = { isa = PBXNativeTarget; '
        'productType = "com.apple.product-type.application"; };\nDevelopmentTeam = YOURTEAMID;\n'
        + 'IPHONEOS_DEPLOYMENT_TARGET = 15.0;\n' * 4
        + ('CODE_SIGN_STYLE = "Automatic"; CODE_SIGN_IDENTITY = "Apple Development"; '
           'PRODUCT_BUNDLE_IDENTIFIER = local.replayjunction.shop; DEVELOPMENT_TEAM = YOURTEAMID;\n') * 2
    )
    scheme = '''<Scheme><BuildAction>{ref}</BuildAction><LaunchAction buildConfiguration="Release">
        <BuildableProductRunnable>{ref}</BuildableProductRunnable></LaunchAction></Scheme>'''

    def test_rejects_mixed_deployment_targets(self):
        with self.assertRaisesRegex(ValueError, 'Expected iOS 15'):
            configure(self.project.replace('15.0', '14.0', 1), '<Scheme/>', 'org.example.store')

    def test_correct_and_stale_targets(self):
        for original in [self.target, 'F' * 24]:
            with self.subTest(original=original):
                ref = (f'<BuildableReference BlueprintIdentifier="{original}" '
                       'BuildableName="ReplayJunction.app" ReferencedContainer="container:ReplayJunction.xcodeproj"/>')
                settings, xml = configure(self.project, self.scheme.format(ref=ref), 'org.example.store')
                self.assertNotIn('YOURTEAMID', settings)
                self.assertEqual(settings.count('"org.example.store"'), 2)
                root = ET.fromstring(xml)
                self.assertEqual(root.find('LaunchAction').get('buildConfiguration'), 'Debug')
                self.assertEqual([ref.get('BlueprintIdentifier') for ref in root.iter('BuildableReference')],
                                 [self.target, self.target])

    def test_rejects_invalid_id_ambiguous_target_or_missing_launch(self):
        for project, bundle, message in [
                (self.project, 'invalid;value', 'bundle ID'),
                (self.project * 2, 'org.example.store', 'one ReplayJunction'),
                (self.project, 'org.example.store', 'Missing build or launch')]:
            with self.assertRaisesRegex(ValueError, message):
                configure(project, '<Scheme/>', bundle)
