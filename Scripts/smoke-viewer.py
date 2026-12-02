#!/usr/bin/env python3
"""Exercise the built viewer with checked-in fixtures and SDL's headless backend."""
import argparse
import os
from pathlib import Path
import plistlib
import shutil
import subprocess
import tempfile
import zlib


def png_pixel(path, x, y):
    """An RGBA pixel of an unfiltered 8-bit RGBA PNG, as sprite-viewer writes them."""
    data = path.read_bytes()
    offset, width, compressed = 8, 0, b''
    while offset < len(data):
        length = int.from_bytes(data[offset:offset + 4], 'big')
        kind, chunk = data[offset + 4:offset + 8], data[offset + 8:offset + 8 + length]
        if kind == b'IHDR':
            width = int.from_bytes(chunk[:4], 'big')
        elif kind == b'IDAT':
            compressed += chunk
        offset += 12 + length
    row = zlib.decompress(compressed)[y * (width * 4 + 1):(y + 1) * (width * 4 + 1)]
    if row[0] != 0:
        raise RuntimeError('Screenshot rows must be unfiltered')
    return tuple(row[1 + x * 4:5 + x * 4])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('viewer', type=Path, help='Path to the built sprite-viewer executable')
    args = parser.parse_args()
    viewer = args.viewer.resolve(strict=True)
    repository = Path(__file__).resolve().parents[1]
    fixtures = repository / 'Tests/SpriteFormatsTests/Fixtures'
    archives = fixtures / 'SceneArchives'
    passed = 0
    with tempfile.TemporaryDirectory(prefix='sprite-viewer-smoke-') as directory:
        root = Path(directory)
        env = dict(os.environ, SDL_VIDEODRIVER='dummy', SDL_RENDER_DRIVER='software', SDL_AUDIO_DRIVER='dummy',
                   SWIFT_BACKTRACE='enable=no', LLVM_PROFILE_FILE=str(root / 'coverage.profraw'))

        def check(label, options, error=None, message=None):
            nonlocal passed
            result = subprocess.run([str(viewer), *map(str, options)], env=env, cwd=root,
                                    capture_output=True, text=True, timeout=30)
            output = result.stdout + result.stderr
            valid = (result.returncode != 0 and error in output) if error else (
                result.returncode == 0 and 'Rendered 3 frames.' in result.stdout
                and (message is None or message in result.stdout))
            if not valid:
                raise RuntimeError(f'{label}: exit {result.returncode}\n{output}')
            passed += 1
            print(f'PASS: {label}')
            return output

        def scene_options(path):
            return ['--sks', path, '--frames', '3']

        mappings = ['--class', 'FixtureGameScene=SKScene', '--class', 'FixtureGameSprite=SKSpriteNode']
        check('custom classes', scene_options(archives / 'custom-classes.sks') + mappings)
        sound_options = scene_options(archives / 'sound-actions.sks')
        check('missing sound', sound_options, message="Sound beep.wav not found; it won't play.")
        # Sounds are found in a folder beside the scene's, as in an app's Sounds group.
        sound_scene = root / 'Audio/Scenes/sounds.sks'
        sound_scene.parent.mkdir(parents=True)
        (root / 'Audio/Sounds').mkdir()
        shutil.copyfile(archives / 'sound-actions.sks', sound_scene)
        shutil.copyfile(repository / 'Tests/SpriteAudioTests/Fixtures/beep.wav', root / 'Audio/Sounds/beep.wav')
        played = check('sound actions', scene_options(sound_scene))
        if any(text in played for text in ('not found', 'unavailable', "can't be decoded")):
            raise RuntimeError(f'The sound must play\n{played}')
        # Audio nodes find their files the same way, including names without an extension.
        audio_scene = root / 'Audio/Scenes/audio.sks'
        shutil.copyfile(archives / 'audio-nodes.sks', audio_scene)
        played = check('audio nodes', scene_options(audio_scene))
        if any(text in played for text in ('not found', 'unavailable', "can't be decoded")):
            raise RuntimeError(f'Audio nodes must play\n{played}')
        check('missing audio node', scene_options(archives / 'audio-nodes.sks'),
              message="Sound beep not found; it won't play.")
        muted = check('muted audio nodes', scene_options(audio_scene) + ['--mute'])
        if 'Muted audio node: beep.' not in muted or 'Muted audio node: beep.wav.' not in muted:
            raise RuntimeError(f'Muted audio nodes must be reported\n{muted}')
        muted = check('muted sound actions', sound_options + ['--mute'])
        if muted.count('Muted archived sound: beep.wav') != 1:
            raise RuntimeError('Expected one diagnostic for the shared muted sound')
        check('mute requires archive', ['--mute', '--frames', '3'], '--mute may be supplied once')
        check('duplicate mute', sound_options + ['--mute', '--mute'], '--mute may be supplied once')
        check('unmapped class', scene_options(archives / 'custom-classes.sks'), 'Node class')
        check('duplicate mapping', scene_options(archives / 'custom-classes.sks') + mappings +
              ['--class', 'FixtureGameScene=SKNode'], 'Duplicate --class')
        check('invalid frame count', ['--frames', '0'], '--frames requires')
        check('duplicate frame option', ['--frames', '3', '--frames', '4'], '--frames requires')
        for name in ['compound-physics', 'edge-physics', 'pinned-physics', 'archived-physics', 'fields', 'color-actions', 'axis-scale-actions', 'resize-actions', 'size-scale-actions', 'set-texture-actions', 'speed-actions', 'reversed-actions', 'reversed-scale-actions', 'reversed-speed-actions', 'child-actions', 'child-path-actions', 'root-path-actions', 'parent-path-actions', 'recursive-path-actions', 'embedded-search-actions', 'wildcard-actions', 'bracket-actions']:
            check(name, scene_options(archives / (name + '.sks')))

        check('warped sprites', scene_options(fixtures / 'Warp/warp.sks'))
        check('shape nodes', scene_options(fixtures / 'Shapes/shapes.sks'))
        check('attributed labels', scene_options(fixtures / 'Labels/attributed.sks'))
        check('tile layouts', scene_options(fixtures / 'Tiles/layouts.sks'))
        check('follow paths', scene_options(archives / 'follow-actions.sks'),
              message="particle action is not run")
        check('emitter fields', scene_options(fixtures / 'Emitters/fields.sks'))
        check('field actions', scene_options(archives / 'field-actions.sks'))
        check('reach actions', scene_options(archives / 'reach-actions.sks'))
        check('emitter colors', scene_options(fixtures / 'Emitters/colors.sks'))
        check('user data', scene_options(fixtures / 'UserData/userdata.sks'),
              message='userData entry when (NSDate) is not imported.')
        # The atlas beside the fixtures is found without --atlas, and image data needs no file.
        textures = check('archived textures', scene_options(fixtures / 'Textures/textures.sks'))
        if 'not found' in textures:
            raise RuntimeError(f'Archived textures must all resolve\n{textures}')
        # Filters need SDL's GPU or OpenGL renderer; the software renderer draws images unfiltered.
        check('filters without shaders', scene_options(fixtures / 'Filters/filters.sks'))

        shapes = check('crop and shape nodes', ['--shapes', '--frames', '3'])
        if 'Clipped shape extent: 60x40' not in shapes:
            raise RuntimeError(f'Crop node must clip the shape to its mask\n{shapes}')

        screenshot = root / 'shapes.png'
        check('screenshot', ['--shapes', '--frames', '3', '--screenshot', screenshot])
        with screenshot.open('rb') as stream:
            header = stream.read(24)
        if header[:8] != b'\x89PNG\r\n\x1a\n' or header[16:24] != (960).to_bytes(4, 'big') + (640).to_bytes(4, 'big'):
            raise RuntimeError('Screenshot must be a 960x640 PNG')
        # Shape shaders need SDL's OpenGL renderer too: in software, shapes draw their fill and
        # stroke colors.
        shaded_shapes = root / 'shape-shaders.png'
        check('shape shaders without OpenGL', ['--shape-shaders', '--frames', '3', '--screenshot', shaded_shapes],
              message='sprites draw without them')
        for (x, y), expected in [((30, 30), (255, 255, 255)), ((260, 26), (255, 255, 255)),
                                 ((660, 30), (255, 128, 64)), ((10, 10), (0, 0, 0))]:
            pixel = png_pixel(shaded_shapes, x, 639 - y)[:3]
            if any(abs(value - want) > 3 for value, want in zip(pixel, expected)):
                raise RuntimeError(f'Shaded shapes must draw without shaders in software: ({x}, {y}) drew {pixel}')
        # The software renderer has no custom blend modes, so screen blending is drawn in passes.
        # An opaque (200, 100, 50) texel screened over the (38, 38, 38) background is
        # S + D(1 - S): (208, 123, 80), lighter than alpha blending and darker than addition.
        screen = root / 'screen.png'
        check('screen blend', scene_options(archives / 'screen-blend.sks') + ['--screenshot', screen])
        pixel = png_pixel(screen, 100, 600)
        if any(abs(value - expected) > 2 for value, expected in zip(pixel, (208, 123, 80, 255))):
            raise RuntimeError(f'Screen blending drew {pixel} instead of (208, 123, 80, 255)')
        # Effect nodes flatten their children: in a half-transparent group the blue square hides
        # the red one where they overlap, as in SpriteKit, instead of both showing through.
        effects = root / 'effects.png'
        check('effect nodes', scene_options(archives / 'effect-nodes.sks') + ['--screenshot', effects])
        for label, point, expected in [('plain node', (80, 80), (64, 32, 127)), ('effect node', (240, 80), (0, 64, 127))]:
            pixel = png_pixel(effects, *point)[:3]
            if any(abs(value - target) > 2 for value, target in zip(pixel, expected)):
                raise RuntimeError(f'{label} overlap drew {pixel} instead of {expected}')
        # Lit sprites need SDL's GPU renderer; the software renderer draws them unlit.
        lit = root / 'lit.png'
        check('lit sprites without shaders', ['--sks', fixtures / 'Lighting/lighting.sks', '--frames', '3',
                                             '--screenshot', lit])
        if png_pixel(lit, 250, 190)[:3] != (255, 255, 255):
            raise RuntimeError(f'Lit sprites must draw unlit without shaders, not {png_pixel(lit, 250, 190)}')
        # Custom shaders need SDL's OpenGL renderer; the software renderer draws without them.
        shaded = root / 'shaded.png'
        check('shaders without OpenGL', ['--sks', fixtures / 'Shaders/shaders.sks', '--frames', '3',
                                         '--screenshot', shaded], message='sprites draw without them')
        pixel = png_pixel(shaded, 180, 160)[:3]
        if any(abs(value - expected) > 3 for value, expected in zip(pixel, (214, 170, 42))):
            raise RuntimeError(f'Shaded sprites must draw without shaders in software, not {pixel}')
        # Video nodes show their video's first frame, decoded with FFmpeg, until they play: the
        # fixture's top half is blue, and its bottom half is green.
        videos = root / 'videos'
        videos.mkdir()
        shutil.copy(archives / 'video-nodes.sks', videos)
        shutil.copy(repository / 'Tests/SpriteVideoTests/Fixtures/counter.mp4', videos)
        video = root / 'video.png'
        check('video nodes', scene_options(videos / 'video-nodes.sks') + ['--screenshot', video])
        for label, point, expected in [('top', (280, 300), (0, 0, 255)), ('bottom', (280, 314), (1, 129, 0)),
                                       ('sized top', (744, 440), (0, 0, 255)), ('sized bottom', (744, 470), (1, 129, 0))]:
            pixel = png_pixel(video, *point)[:3]
            if any(abs(value - target) > 3 for value, target in zip(pixel, expected)):
                raise RuntimeError(f'Video {label} drew {pixel} instead of {expected}')
        check('missing video', scene_options(archives / 'video-nodes.sks'), message='Video counter.mp4 not found')
        check('screenshot requires frames', ['--shapes', '--screenshot', screenshot], '--screenshot requires')
        check('screenshot requires path', ['--shapes', '--frames', '3', '--screenshot'], '--screenshot requires')

        scene = root / 'scene.sks'
        target = root / 'ReferenceTarget.sks'
        shutil.copyfile(archives / 'references.sks', scene)
        shutil.copyfile(archives / 'custom-classes.sks', target)
        check('references with class mappings', scene_options(scene) + mappings)
        shutil.copyfile(archives / 'sound-actions.sks', target)
        muted = check('muted sound in shared references', scene_options(scene) + ['--mute'])
        if muted.count('Muted archived sound: beep.wav') != 1:
            raise RuntimeError('Referenced scenes must share the muted sound resolver cache')
        shutil.copyfile(archives / 'custom-classes.sks', target)
        with scene.open('rb') as stream:
            reference_archive = plistlib.load(stream)
        reference_archive['$objects'] = [
            'ReferenceTarget.sks' if value == 'ReferenceTarget' else value
            for value in reference_archive['$objects']]
        with scene.open('wb') as stream:
            plistlib.dump(reference_archive, stream, fmt=plistlib.FMT_BINARY)
        check('explicit reference extension', scene_options(scene) + mappings)
        target.unlink()
        check('missing reference', scene_options(scene),
              message='Scene ReferenceTarget.sks not found; leaving its reference node empty.')
        shutil.copyfile(scene, target)
        check('cyclic reference', scene_options(scene), 'Cyclic reference node')

        # Derive an atlas reference from a native fixture without modifying repository assets.
        with (archives / 'reference-target.sks').open('rb') as stream:
            atlas_archive = plistlib.load(stream)
        objects = atlas_archive['$objects']
        textures = [value for value in objects if isinstance(value, dict) and '$class' in value
                    and objects[value['$class'].data].get('$classname') == 'SKTexture']
        if not textures:
            raise RuntimeError('Reference fixture contains no texture to exercise')
        for texture in textures:
            texture['_originalAtlasName'] = 'sample'
            texture['_subTextureName'] = 'wide.png'
        with scene.open('wb') as stream:
            plistlib.dump(atlas_archive, stream, fmt=plistlib.FMT_BINARY)
        for extension in ['atlas', 'atlasc']:
            check(extension, scene_options(scene) + ['--atlas', fixtures / ('SpriteKit/sample.' + extension)])
        check('missing atlas', scene_options(scene),
              message='Atlas sample not found beside the scene; drawing placeholders. Supply it with --atlas.')
        check('missing atlas argument', scene_options(scene) + ['--atlas'], '--atlas requires')
        check('duplicate atlas name', scene_options(scene) + [
            '--atlas', fixtures / 'SpriteKit/sample.atlas', '--atlas', fixtures / 'SpriteKit/sample.atlasc'],
            'Duplicate atlas name')
        for texture in textures:
            texture['_subTextureName'] = 'missing.png'
        with scene.open('wb') as stream:
            plistlib.dump(atlas_archive, stream, fmt=plistlib.FMT_BINARY)
        check('missing atlas entry', scene_options(scene) + ['--atlas', fixtures / 'SpriteKit/sample.atlas'],
              message='Image missing not found in atlas sample; drawing a placeholder.')

        # A scene in a project subfolder finds images in a parent asset catalog.
        project = root / 'Project'
        levels = project / 'Levels'
        levels.mkdir(parents=True)
        for texture in textures:
            texture.pop('_originalAtlasName', None)
            texture.pop('_subTextureName', None)
            objects[texture['_imgName'].data] = 'hero.png'
        catalog_scene = levels / 'scene.sks'
        with catalog_scene.open('wb') as stream:
            plistlib.dump(atlas_archive, stream, fmt=plistlib.FMT_BINARY)
        check('image missing without catalog', scene_options(catalog_scene),
              message='Image hero.png not found; drawing a placeholder.')
        shutil.copytree(fixtures / 'AssetCatalogs/Sample.xcassets', project / 'Assets.xcassets')
        check('asset catalog image', scene_options(catalog_scene))

        # Named tile sets are found in parent folders unless --tilesets is given.
        tile_scene = levels / 'map.sks'
        shutil.copyfile(archives / 'tiles-external.sks', tile_scene)
        shutil.copytree(fixtures / 'SpriteKit', project / 'SpriteKit')  # Tile images: ../SpriteKit/...
        check('tile set missing without archive', scene_options(tile_scene), 'missingTileSet')
        shutil.copyfile(archives / 'tilesets.sks', project / 'TileSets.sks')
        check('tile set archive in parent folder', scene_options(tile_scene))
        check('explicit tile sets skip discovery', scene_options(tile_scene) + [
            '--tilesets', archives / 'tilesets.sks'])

        # Label fonts are found by PostScript name in the project, else the built-in font is used.
        with (archives / 'scene.sks').open('rb') as stream:
            label_archive = plistlib.load(stream)
        label_archive['$objects'] = ['SmokeTest-Regular' if value == 'Menlo' else value
                                     for value in label_archive['$objects']]
        label_scene = levels / 'label.sks'
        with label_scene.open('wb') as stream:
            plistlib.dump(label_archive, stream, fmt=plistlib.FMT_BINARY)
        output = check('unknown label font', scene_options(label_scene))
        if 'Font SmokeTest-Regular not found; using the built-in bitmap font.' not in output:
            raise RuntimeError(f'Unknown fonts must fall back to the built-in font\n{output}')
        label_archive['$objects'] = ['Inter-Regular' if value == 'SmokeTest-Regular' else value
                                     for value in label_archive['$objects']]
        with label_scene.open('wb') as stream:
            plistlib.dump(label_archive, stream, fmt=plistlib.FMT_BINARY)
        (project / 'Fonts').mkdir()
        shutil.copyfile(repository / 'Tests/SpriteTextTests/Fixtures/Inter-Regular-ASCII.ttf',
                        project / 'Fonts/Inter-Regular-ASCII.ttf')
        output = check('label font in project', scene_options(label_scene))
        if 'not found' in output:
            raise RuntimeError(f'The project font must be used\n{output}')
    print(f'{passed} viewer smoke checks passed.')


if __name__ == '__main__':
    main()
