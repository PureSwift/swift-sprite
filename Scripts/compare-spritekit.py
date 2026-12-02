#!/usr/bin/env python3
"""Render SpriteKit scene archives with sprite-viewer and with Apple's SpriteKit, then rank differences.

macOS only: needs Xcode (swiftc, actool), SpriteKit and Metal. Each scene is captured after
the same number of fixed 1/60 second frames at 960x640. The output folder receives, per scene,
a composite image (sprite-viewer | SpriteKit | difference) and a report sorted by difference.
"""
import argparse
import hashlib
import os
from pathlib import Path
import plistlib
import shutil
import subprocess
import sys

REPOSITORY = Path(__file__).resolve().parents[1]
# Seconds each step may take before its scene is reported as failed, so a stuck tool (actool
# occasionally stops responding) can't stall the whole run.
STEP_TIMEOUT = 120


class StepFailed(Exception):
    pass


def run(label, command, **options):
    """Runs a step's command, raising StepFailed if it fails or runs out of time."""
    try:
        result = subprocess.run(command, capture_output=True, text=True, timeout=STEP_TIMEOUT, **options)
    except subprocess.TimeoutExpired:
        raise StepFailed(f'{label}: no result after {STEP_TIMEOUT} seconds')
    if result.returncode != 0:
        raise StepFailed(f'{label}: {last_line(result)}')
    return result
RESOURCE_DEPTH = 4  # The scene's folder and three parents, as the viewer searches.


def resource_folders(scene):
    folders, folder = [], scene.parent
    for _ in range(RESOURCE_DEPTH):
        folders.append(folder)
        folder = folder.parent
    return folders


def build_tool(output):
    source = REPOSITORY / 'Scripts/spritekit-reference.swift'
    tool = output / 'tool/spritekit-reference'
    if not tool.exists() or tool.stat().st_mtime < source.stat().st_mtime:
        tool.parent.mkdir(parents=True, exist_ok=True)
        subprocess.run(['xcrun', 'swiftc', '-O', str(source), '-o', str(tool)], check=True)
    return tool


def make_bundle(scene, tool, output):
    """An app bundle whose resources hold what SpriteKit would find in the scene's app."""
    folders = resource_folders(scene)
    catalogs = [entry for folder in folders if folder.is_dir()
                for entry in sorted(folder.iterdir()) if entry.suffix == '.xcassets']
    key = hashlib.sha256('\n'.join([str(scene.parent)] + list(map(str, catalogs))).encode()).hexdigest()[:16]
    bundle = output / 'bundles' / key / 'Reference.app'
    executable = bundle / 'Contents/MacOS/spritekit-reference'
    if executable.exists() and executable.stat().st_mtime >= tool.stat().st_mtime:
        return executable
    if bundle.exists():
        shutil.rmtree(bundle)
    resources = bundle / 'Contents/Resources'
    resources.mkdir(parents=True)
    executable.parent.mkdir(parents=True)
    shutil.copy2(tool, executable)
    with (bundle / 'Contents/Info.plist').open('wb') as stream:
        plistlib.dump({'CFBundleExecutable': 'spritekit-reference', 'CFBundlePackageType': 'APPL',
                       'CFBundleIdentifier': 'local.spritekit-reference.' + key}, stream)
    if catalogs:
        command = ['xcrun', 'actool', *map(str, catalogs), '--compile', str(resources), '--platform', 'macosx',
                   '--minimum-deployment-target', '15.0', '--output-format', 'human-readable-text']
        # actool's helper service occasionally fails or stops responding; one retry covers that.
        for attempt in range(2):
            try:
                result = subprocess.run(command, capture_output=True, text=True, timeout=STEP_TIMEOUT)
            except subprocess.TimeoutExpired:
                result = None
                continue
            if result.returncode == 0:
                break
        else:
            if result is None:
                raise StepFailed(f'actool: no result after {STEP_TIMEOUT} seconds')
            errors = [line.strip() for line in (result.stdout + result.stderr).splitlines() if ': error:' in line]
            raise StepFailed('actool: ' + (errors[0] if errors else f'exit {result.returncode}')[:200])
    # Loose images beside the scene, and archives (tile sets, references) in the searched folders.
    for index, folder in enumerate(folders):
        if not folder.is_dir():
            continue
        for entry in sorted(folder.iterdir()):
            wanted = entry.suffix == '.sks' or (index == 0 and entry.suffix.lower() in ('.png', '.jpg'))
            if wanted and entry.is_file() and not (resources / entry.name).exists():
                (resources / entry.name).symlink_to(entry)
    # Atlases in the searched folders or their subfolders, as the viewer finds them; a compiled
    # atlas wins over its source folder.
    for folder in folders:
        if not folder.is_dir():
            continue
        for directory in [folder] + sorted(entry for entry in folder.iterdir() if entry.is_dir()):
            for entry in sorted(directory.iterdir(), key=lambda entry: entry.suffix != '.atlasc'):
                name = entry.with_suffix('').name
                taken = (resources / (name + '.atlasc')).exists() or (resources / (name + '.atlas')).exists()
                if entry.suffix in ('.atlas', '.atlasc') and entry.is_dir() and not taken:
                    (resources / entry.name).symlink_to(entry)
    return executable


def with_original_classes(scene, output):
    """The archive, with app-defined classes renamed to the SpriteKit class the Scene Editor recorded
    in `_originalClass`, as the viewer loads them. Returns the scene itself when nothing changes."""
    with scene.open('rb') as stream:
        archive = plistlib.load(stream)
    objects = archive.get('$objects', [])

    def value(item):
        return objects[item.data] if isinstance(item, plistlib.UID) else item

    renamed = False
    for entry in objects:
        if not (isinstance(entry, dict) and isinstance(entry.get('$class'), plistlib.UID)):
            continue
        original, descriptor = value(entry.get('_originalClass')), value(entry['$class'])
        name = descriptor.get('$classname', '')
        if isinstance(original, str) and original.startswith('SK') and not original.startswith('SKEditor') \
                and not name.startswith('SK'):
            descriptor['$classname'], descriptor['$classes'] = original, [original, 'NSObject']
            renamed = True
    if not renamed:
        return scene
    digest = hashlib.sha256(str(scene).encode()).hexdigest()[:16]
    prepared = output / 'archives' / digest / scene.name
    prepared.parent.mkdir(parents=True, exist_ok=True)
    with prepared.open('wb') as stream:
        plistlib.dump(archive, stream, fmt=plistlib.FMT_BINARY)
    return prepared


def last_line(result):
    lines = [line for line in (result.stdout + result.stderr).splitlines() if line.strip()]
    return lines[-1][:200] if lines else f'exit {result.returncode}'


def main():
    global STEP_TIMEOUT
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('viewer', type=Path, help='Path to the built sprite-viewer executable')
    parser.add_argument('scenes', type=Path, nargs='*',
                        default=[REPOSITORY / '.build/tutorials/2d-apple-games-3'],
                        help='Scene archives or folders to search (default: the tutorial samples)')
    parser.add_argument('--output', type=Path, default=REPOSITORY / '.build/spritekit-comparison')
    parser.add_argument('--frames', type=int, default=3)
    parser.add_argument('--timeout', type=int, default=STEP_TIMEOUT,
                        help='Seconds a step may take before its scene is reported as failed')
    args = parser.parse_args()
    STEP_TIMEOUT = args.timeout
    if sys.platform != 'darwin':
        parser.error('SpriteKit comparison requires macOS')

    output = args.output.resolve()
    images = output / 'images'
    images.mkdir(parents=True, exist_ok=True)
    tool = build_tool(output)
    scenes = sorted({scene.resolve() for path in args.scenes
                     for scene in ([path] if path.suffix == '.sks' else path.rglob('*.sks'))
                     if '__MACOSX' not in scene.parts and scene.name not in ('Actions.sks', 'TileSets.sks')})
    # Screenshots use a hidden window and the platform GPU renderer at one pixel per point.
    env = dict(os.environ, SWIFT_BACKTRACE='enable=no')
    common = os.path.commonpath([scene.parent for scene in scenes]) if len(scenes) > 1 else scenes[0].parent

    rows = []
    for number, scene in enumerate(scenes, 1):
        name = str(scene.relative_to(common)).replace('/', '__').removesuffix('.sks')
        ours, reference, composite = (images / f'{name}.{kind}.png' for kind in ('ours', 'spritekit', 'compare'))
        print(f'[{number}/{len(scenes)}] {scene.relative_to(common)}', flush=True)
        try:
            run('sprite-viewer', [str(args.viewer), '--sks', str(scene), '--mute', '--frames', str(args.frames),
                                  '--screenshot', str(ours)], env=env)
            executable = make_bundle(scene, tool, output)
            spritekit = run('SpriteKit', [str(executable), 'render', str(with_original_classes(scene, output)),
                                          str(reference), str(args.frames)])
            comparison = run('compare', [str(tool), 'compare', str(ours), str(reference), str(composite)])
        except StepFailed as error:
            rows.append((None, None, scene, str(error)))
            continue
        mean, differing = map(float, comparison.stdout.split())
        warnings = sorted({line.split('] ', 1)[-1] for line in spritekit.stderr.splitlines()
                           if 'SKTexture' in line or 'Unable to load' in line})
        rows.append((mean, differing, scene, '; '.join(warnings)[:300]))

    compared = sorted((row for row in rows if row[0] is not None), key=lambda row: -row[0])
    failed = [row for row in rows if row[0] is None]
    with (output / 'report.tsv').open('w') as report:
        report.write('mean difference\tpixels differing %\tscene\tnotes\n')
        for mean, differing, scene, notes in compared:
            report.write(f'{mean:.2f}\t{differing:.2f}\t{scene.relative_to(common)}\t{notes}\n')
        for _, _, scene, notes in failed:
            report.write(f'\t\t{scene.relative_to(common)}\t{notes}\n')
    close = sum(1 for row in compared if row[1] < 1)
    print(f'\nCompared {len(compared)} scenes ({close} with under 1% of pixels differing); '
          f'{len(failed)} could not be compared.')
    print(f'Report: {output / "report.tsv"}\nImages: {images}')


if __name__ == '__main__':
    main()
