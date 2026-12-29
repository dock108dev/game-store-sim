#!/usr/bin/env python3
"""Export Replay Junction into a new directory and prepare its personal Xcode scheme."""

import argparse
from pathlib import Path
import re
import subprocess
import xml.etree.ElementTree as ET


def configure(project, scheme, bundle):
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
    launch.set('buildConfiguration', 'Debug')
    # Let Xcode set the local Personal Team after the unsigned build.
    project = project.replace('= YOURTEAMID;', '= "";').replace(
        'PRODUCT_BUNDLE_IDENTIFIER = local.replayjunction.shop;',
        f'PRODUCT_BUNDLE_IDENTIFIER = "{bundle}";'
    )
    return project, ET.tostring(root, encoding='utf-8', xml_declaration=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output', type=Path, help='New directory outside the repository')
    parser.add_argument('--bundle', required=True, help='Your stable bundle ID')
    parser.add_argument('--engine', default='/Applications/Godot.app/Contents/MacOS/Godot')
    args = parser.parse_args()
    source = Path(__file__).resolve().parents[1]
    output = args.output.resolve()
    if source.parent in output.parents or output.exists():
        parser.error('Choose a new output directory outside the repository.')
    if subprocess.check_output([args.engine, '--version'], text=True).strip() != '4.6.2.stable.official.71f334935':
        parser.error('Use Godot Standard 4.6.2 and matching templates.')
    output.mkdir(parents=True)
    for command in [['--editor', '--import', '--quit'],
                    ['--export-debug', 'Shop iOS', str(output / 'ReplayJunction.ipa')]]:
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
        settings, xml = configure(project.read_text(), scheme.read_bytes(), args.bundle)
    except (ValueError, ET.ParseError, OSError) as error:
        parser.error(str(error))
    project.write_text(settings)
    scheme.write_bytes(xml)
    print(f'Debug project prepared. Select your Personal Team in Xcode.\n{xcode}')


if __name__ == '__main__':
    main()
