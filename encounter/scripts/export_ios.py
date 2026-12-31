#!/usr/bin/env python3
"""Export an unsigned Shop iOS project for personal use or Release rehearsal."""

import argparse
import configparser
import hashlib
from pathlib import Path
import plistlib
import re
import subprocess
import tempfile
import xml.etree.ElementTree as ET


def check_preset(path):
    # Check before invoking Godot. An ordinary iOS export can call xcodebuild.
    presets = configparser.ConfigParser(interpolation=None)
    presets.read(path)
    shops = [section for section in presets if presets[section].get('name') == '"Shop iOS"']
    if len(shops) != 1 or presets[shops[0]].get('custom_features') != '"shop_floor"' or (
            presets.get(shops[0] + '.options', 'application/export_project_only', fallback='') != 'true'):
        raise ValueError('Expected a project-only Shop iOS preset with shop_floor')


def configure(project, scheme, bundle, release=False):
    """Only accept the single-app layout exported by the pinned Godot template."""
    if not re.fullmatch(r'[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+', bundle):
        raise ValueError('Choose a bundle ID like com.yourname.replayjunction')
    targets = re.findall(
        r'([0-9A-F]{24}) /\* ReplayJunction \*/ = \{\s*isa = PBXNativeTarget;', project
    )
    if (len(targets) != 1 or project.count('isa = PBXNativeTarget;') != 1 or
            'productType = "com.apple.product-type.application";' not in project):
        raise ValueError('Expected one ReplayJunction app target')
    if (project.count('CODE_SIGN_STYLE = "Automatic";') != 2 or
            project.count('CODE_SIGN_IDENTITY = "Apple Development";') < 2 or
            project.count('PRODUCT_BUNDLE_IDENTIFIER = local.replayjunction.shop;') != 2 or
            project.count('= YOURTEAMID;') != 3):
        raise ValueError('Expected a fresh Shop iOS export with automatic signing')
    # Project and app each have Debug and Release configurations.
    if re.findall(r'IPHONEOS_DEPLOYMENT_TARGET\s*=\s*([^;]+);', project) != ['15.0'] * 4:
        raise ValueError('Expected iOS 15.0 for both project and app in Debug and Release')
    root = ET.fromstring(scheme)
    launch = root.find('LaunchAction')
    if (root.find('BuildAction//BuildableReference') is None or
            root.find('LaunchAction/BuildableProductRunnable/BuildableReference') is None):
        raise ValueError('Missing build or launch target')
    for ref in root.iter('BuildableReference'):
        if (ref.get('BuildableName') != 'ReplayJunction.app' or
                ref.get('ReferencedContainer') != 'container:ReplayJunction.xcodeproj'):
            raise ValueError('Unexpected scheme reference')
        ref.set('BlueprintIdentifier', targets[0])
    if release:
        archive = root.find('ArchiveAction')
        if archive is None:
            raise ValueError('Missing Release archive action')
        archive.set('buildConfiguration', 'Release')
    launch.set('buildConfiguration', 'Release' if release else 'Debug')
    # Let Xcode set the authorized development team after the unsigned build.
    project = project.replace('= YOURTEAMID;', '= "";').replace(
        'PRODUCT_BUNDLE_IDENTIFIER = local.replayjunction.shop;',
        f'PRODUCT_BUNDLE_IDENTIFIER = "{bundle}";'
    )
    return project, ET.tostring(root, encoding='utf-8', xml_declaration=True)


def check_manifest(path):
    manifest = plistlib.loads(path.read_bytes())
    if (manifest.get('NSPrivacyTracking') is not False or
            manifest.get('NSPrivacyTrackingDomains') or manifest.get('NSPrivacyCollectedDataTypes')):
        raise ValueError('Review the privacy resource and data declarations')
    reasons = {item['NSPrivacyAccessedAPIType']: set(item['NSPrivacyAccessedAPITypeReasons'])
               for item in manifest.get('NSPrivacyAccessedAPITypes', [])}
    if reasons != {
            'NSPrivacyAccessedAPICategoryFileTimestamp': {'C617.1'},
            'NSPrivacyAccessedAPICategorySystemBootTime': {'35F9.1'},
            'NSPrivacyAccessedAPICategoryDiskSpace': {'E174.1', '85F4.1'}}:
        raise ValueError('Review changes to Godot required-reason declarations')


def check_permissions(settings):
    for key, value in settings.items():
        # iOS can prefer a device or platform override to the unqualified key.
        base = re.split('[-~]', key, maxsplit=1)[0]
        if base == 'NSBonjourServices' or (base in ('UIBackgroundModes', 'UIFileSharingEnabled') and value):
            raise ValueError('Review new capabilities before exporting')
        if 'UsageDescription' in key:
            raise ValueError('Review permissions and purpose strings before exporting')


def check_privacy(output, project):
    if project.count('PrivacyInfo.xcprivacy in Resources') != 2:
        raise ValueError('Expected one privacy resource')
    check_manifest(output / 'PrivacyInfo.xcprivacy')
    app = output / 'ReplayJunction'
    info = app / 'ReplayJunction-Info.plist'
    settings = plistlib.loads(info.read_bytes())
    if plistlib.loads((app / 'ReplayJunction.entitlements').read_bytes()):
        raise ValueError('Review new entitlements before exporting')
    # The template adds three empty purpose strings. The shop uses none of these APIs.
    for key in ('NSCameraUsageDescription', 'NSMicrophoneUsageDescription',
                'NSPhotoLibraryUsageDescription'):
        if settings.get(key) == '':
            del settings[key]
    check_permissions(settings)
    info.write_bytes(plistlib.dumps(settings, sort_keys=False))


def check_built_app(app, bundle):
    """Inspect what Xcode actually packaged, including generated settings."""
    settings = plistlib.loads((app / 'Info.plist').read_bytes())
    check_permissions(settings)
    check_manifest(app / 'PrivacyInfo.xcprivacy')
    if settings['CFBundleIdentifier'] != bundle:
        raise ValueError('Built app identity differs from the requested project')
    print('Verified packaged privacy manifest, no purpose strings and expected app identity.')


def check_pack(engine, output):
    pack = output / 'ReplayJunction.pck'
    icons = output / 'ReplayJunction/Images.xcassets/AppIcon.appiconset'
    probe = Path(__file__).resolve().with_name('check_ios_pack.gd')
    with tempfile.TemporaryDirectory(dir=output) as scratch:
        result = subprocess.run(
            [engine, '--headless', '--main-pack', str(pack), '--script', str(probe),
             '--', scratch, str(icons)], text=True, stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT, timeout=90)
        if result.returncode or 'ERROR:' in result.stdout or 'single payment and opaque marketing icon' not in result.stdout:
            raise ValueError(result.stdout or 'Shop pack probe failed')
    print('Verified shop, starter save, single payment after reload and app icons. PCK SHA-256:', hashlib.sha256(pack.read_bytes()).hexdigest())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output', type=Path, help='New directory outside the repository')
    parser.add_argument('--bundle', required=True, help='Your stable bundle ID')
    parser.add_argument('--engine', default='/Applications/Godot.app/Contents/MacOS/Godot')
    parser.add_argument('--release-rehearsal', action='store_true',
                        help='Prepare a separate unsigned project using the Release engine')
    args = parser.parse_args()
    source = Path(__file__).resolve().parents[1]
    output = args.output.resolve()
    if source.parent in output.parents or output.exists():
        parser.error('Choose a new output directory outside the repository.')
    try:
        check_preset(source / 'export_presets.cfg')
    except (configparser.Error, ValueError) as error:
        parser.error(str(error))
    if subprocess.check_output([args.engine, '--version'], text=True).strip() != '4.6.2.stable.official.71f334935':
        parser.error('Use Godot Standard 4.6.2 and matching templates.')
    output.mkdir(parents=True)
    mode = '--export-release' if args.release_rehearsal else '--export-debug'
    for command in [['--editor', '--import', '--quit'],
                    [mode, 'Shop iOS', str(output / 'ReplayJunction.ipa')]]:
        result = subprocess.run([args.engine, '--headless', '--path', str(source), *command],
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        if result.returncode or 'ERROR:' in result.stdout:
            parser.error(result.stdout)
    xcode = output / 'ReplayJunction.xcodeproj'
    project = xcode / 'project.pbxproj'
    scheme = xcode / 'xcshareddata/xcschemes/ReplayJunction.xcscheme'
    for resource in ['ReplayJunction.pck', 'ReplayJunction.xcframework/ios-arm64/libgodot.a',
                     'MoltenVK.xcframework/ios-arm64/libMoltenVK.a']:
        path = output / resource
        if not path.is_file() or not path.stat().st_size:
            parser.error(f'Missing or empty {resource}')
    try:
        settings, xml = configure(project.read_text(), scheme.read_bytes(), args.bundle,
                                  args.release_rehearsal)
        check_privacy(output, settings)
        check_pack(args.engine, output)
    except (ValueError, ET.ParseError, OSError, KeyError, plistlib.InvalidFileException,
            subprocess.TimeoutExpired) as error:
        parser.error(str(error))
    project.write_text(settings)
    scheme.write_bytes(xml)
    if args.release_rehearsal:
        print(f'Unsigned Release project for local checks only.\n{xcode}')
    else:
        print(f'Debug project prepared. Select the authorized development team in Xcode. Keep the same team and bundle ID for updates.\n{xcode}')


if __name__ == '__main__':
    main()
