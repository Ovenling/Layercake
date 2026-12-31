#!/usr/bin/env python3
"""Exercise the shipped addon through LuaLS's public LSP protocol."""
import argparse
import json
import os
from pathlib import Path
import queue
import shutil
import subprocess
import tempfile
import threading
import time

ROOT = Path(__file__).resolve().parents[2]
ADDON = ROOT / 'addons/luals/layercake'


class Server:
    def __init__(self, executable, workspace, plugin=True):
        self.inbox, self.responses, self.diagnostics = queue.Queue(), {}, {}
        self.serial = 0
        self.settings = {
            'runtime': {'version': 'Lua 5.4'},
            'workspace': {'checkThirdParty': False, 'library': [str(ADDON / 'library')]},
            'diagnostics': {'disable': ['unused-local', 'unused-function']},
            'completion': {'maxSuggestCount': 512},
        }
        if plugin:
            self.settings['runtime']['plugin'] = str(ADDON / 'plugin.lua')
        self.stderr = (workspace / 'stderr.log').open('wb')
        self.process = subprocess.Popen([executable, '--logpath=' + str(workspace / 'logs'),
                                         '--metapath=' + str(workspace / 'meta')],
                                        cwd=workspace, stdin=subprocess.PIPE,
                                        stdout=subprocess.PIPE, stderr=self.stderr)
        threading.Thread(target=self.read, daemon=True).start()
        self.request('initialize', {
            'processId': os.getpid(), 'rootUri': workspace.as_uri(),
            'initializationOptions': {'trustByClient': True},
            'workspaceFolders': [{'uri': workspace.as_uri(), 'name': 'layercake-addon-test'}],
            'capabilities': {'workspace': {'configuration': True}, 'textDocument': {
                'hover': {'contentFormat': ['markdown']},
                'completion': {'completionItem': {'snippetSupport': False}},
            }},
        })
        self.notify('initialized', {})

    def send(self, data):
        payload = json.dumps(data).encode()
        self.process.stdin.write(('Content-Length: %d\r\n\r\n' % len(payload)).encode() + payload)
        self.process.stdin.flush()

    def read(self):
        try:
            while True:
                headers = {}
                while True:
                    line = self.process.stdout.readline()
                    if not line:
                        return
                    if line in (b'\n', b'\r\n'):
                        break
                    key, value = line.decode().split(':', 1)
                    headers[key.lower()] = value.strip()
                body = self.process.stdout.read(int(headers['content-length']))
                self.inbox.put(json.loads(body))
        except Exception as error:
            self.inbox.put({'reader_error': str(error)})

    def pump(self):
        try:
            message = self.inbox.get(timeout=.1)
        except queue.Empty:
            if self.process.poll() is not None:
                raise RuntimeError('LuaLS exited: ' + str(self.process.returncode))
            return
        if 'reader_error' in message:
            raise RuntimeError(message['reader_error'])
        if 'method' in message:
            if message['method'] == 'textDocument/publishDiagnostics':
                params = message['params']
                self.diagnostics[params['uri']] = params.get('diagnostics', [])
            if 'id' in message:
                result = [self.settings for _ in message.get('params', {}).get('items', [])] \
                    if message['method'] == 'workspace/configuration' else None
                self.send({'jsonrpc': '2.0', 'id': message['id'], 'result': result})
        elif 'id' in message:
            self.responses[message['id']] = message

    def request(self, method, params, timeout=30):
        self.serial += 1
        identifier = self.serial
        self.send({'jsonrpc': '2.0', 'id': identifier, 'method': method, 'params': params})
        deadline = time.monotonic() + timeout
        while identifier not in self.responses:
            if time.monotonic() >= deadline:
                raise TimeoutError(method)
            self.pump()
        response = self.responses.pop(identifier)
        if 'error' in response:
            raise RuntimeError(response['error'])
        return response.get('result')

    def notify(self, method, params):
        self.send({'jsonrpc': '2.0', 'method': method, 'params': params})

    def close(self):
        try:
            self.request('shutdown', None, timeout=5)
            self.notify('exit', {})
            try:
                self.process.wait(timeout=5)
            except subprocess.TimeoutExpired:
                self.process.terminate()
                self.process.wait(timeout=5)
        finally:
            if self.process.poll() is None:
                self.process.kill()
                self.process.wait()
            self.stderr.close()


def position(text, name):
    for line, value in enumerate(text.splitlines()):
        if 'local ' + name + ' =' in value:
            return {'line': line, 'character': value.index(name) + 1}
    raise ValueError(name)


def run(executable, plugin, artifacts=None):
    text = (Path(__file__).parent / 'probe.lua').read_text()
    with tempfile.TemporaryDirectory(prefix='layercake-luals-') as directory:
        workspace = Path(directory)
        source = workspace / 'probe.lua'
        source.write_text(text)
        server = Server(executable, workspace, plugin)
        uri = source.as_uri()
        try:
            server.notify('textDocument/didOpen', {'textDocument': {
                'uri': uri, 'languageId': 'lua', 'version': 1, 'text': text}})
            deadline = time.monotonic() + 15
            while uri not in server.diagnostics and time.monotonic() < deadline:
                server.pump()
            expected = {
                'inferred_camera': 'Camera', 'inferred_cube': 'Mesh', 'nested_mesh': 'Mesh',
                'numeric_child': 'Node', 'orbit_camera': 'Camera', 'inferred_button': 'Button',
                'button_face': 'Rectangle', 'window_header': 'Path',
                'keyboard_label': 'Text', 'keyboard_bounds': 'PathBounds',
                'nested_text': 'Text', 'slot_text': 'Text', 'options_mesh': 'Mesh',
                'unusual_text': 'Text', 'dynamic_child': 'Node',
                'changed_child': 'Node', 'multiline_text': 'Text',
                'setup_text': 'Text', 'setup_mesh': 'Mesh',
                'content_text': 'Text',
                'root_child': 'Node',
                'fire_effect': 'NativeEffect',
                'edge_water': 'NativeEffect',
                'collection_money_flow': 'NativeEffect',
                'collection_lava_stream': 'NativeEffect',
                'collection_sketched_border': 'NativeEffect',
                'marker_outline_effect': 'NativeEffect',
                'collection_god_rays': 'NativeEffect',
                'collection_speed_lines': 'NativeEffect',
                'collection_glitch_border': 'NativeEffect',
                'collection_police_tape': 'NativeEffect',
                'collection_neon_tube': 'NativeEffect',

                'smoke_effect': 'NativeEffect',
                'vines_effect': 'NativeEffect',
                'lightning_effect': 'NativeEffect',
                'spiral_transition': 'Transition',
                'blur_effect': 'BlurEffect',
                'burn_effect': 'FilmBurnEffect',
                'shader_background': 'ShaderBackground',
                'generated_graphic': 'GeneratedGraphic',
                'jelly_effect': 'NativeEffect',
                'chrome_effect': 'NativeEffect',
                'circuit_effect': 'NativeEffect',
                'ascii_effect': 'NativeEffect',
                'spell_effect': 'NativeEffect',
                'mono_effect': 'NativeEffect',
                'curl_effect': 'NativeEffect',
                'inferred_family': 'GenealogicalTree',
                'inferred_organization': 'OrganizationChart',
                'inferred_mind': 'MindMap', 'inferred_bracket': 'TournamentBracket',
                'inferred_schema': 'DatabaseSchema', 'inferred_dependency': 'DependencyGraph',
                'inferred_decision': 'DecisionTree', 'inferred_fish': 'Fishbone',
            }
            for name, kind in expected.items():
                hover = server.request('textDocument/hover', {'textDocument': {'uri': uri},
                                                             'position': position(text, name)})
                value = json.dumps(hover)
                assert 'Layercake.' + kind in value, (name, kind, hover)
                print('PASS hover', name, kind, flush=True)
            for name, fields in [('inferred_camera', {'camera', 'cube', 'nested'}),
                                 ('orbit_camera', {'orbit'})]:
                point = position(text, name)
                line = text.splitlines()[point['line']]
                point['character'] = line.index('.children.') + len('.children.')
                completion = server.request('textDocument/completion', {
                    'textDocument': {'uri': uri}, 'position': point,
                    'context': {'triggerKind': 2, 'triggerCharacter': '.'}})
                items = completion.get('items', []) if isinstance(completion, dict) else completion or []
                labels = {item['label'] for item in items}
                assert fields <= labels and 'fake' not in labels, labels
                print('PASS completion', name, flush=True)
            point = position(text, 'jelly_effect')
            point['character'] = text.splitlines()[point['line']].index('.fx.') + len('.fx.')
            completion = server.request('textDocument/completion', {
                'textDocument': {'uri': uri}, 'position': point,
                'context': {'triggerKind': 2, 'triggerCharacter': '.'}})
            items = completion.get('items', []) if isinstance(completion, dict) else completion or []
            labels = {item['label'] for item in items}
            assert {'jelly', 'bevel_light', 'edge_current', 'rain_lens', 'heat_haze',
                    'engraving', 'sequin_flip', 'cracked_glaze'} <= labels, labels
            assert {'liquid_chrome', 'oil_slick', 'caustic_light', 'ripple_lens', 'glass_tiles',
                    'led_matrix', 'embroidered_stitch', 'vinyl_groove'} <= labels, labels
            assert {'cmyk_press',
                    'pin_art', 'sliding_tiles', 'wave_ribbons', 'vhs_tracking',
                    'lacquer', 'circuit_trace', 'cut_crystal', 'anamorphic_flare',
                    'diffraction_spikes', 'glitter_coat'} <= labels, labels
            assert {'lenticular_tilt', 'parallax_relief', 'radial_slats',
                    'polar_wrap', 'recursive_zoom', 'spectral_echo',
                    'halation', 'crt_display', 'laser_raster', 'pencil_wobble',
                    'ascii_mosaic',
                    'liquid_warp', 'dot_orbit'} <= labels, labels
            assert {'chromatic_breath', 'focus_orbit', 'spherical_wrap', 'cylindrical_wrap',
                    'glass_orb', 'xray_scan',
                    'blueprint_scan', 'cyanotype',
                    'echo_zoom', 'echo_rotate', 'radar_sweep', 'signal_blocks',
                    'seven_segment', 'glyph_rain',
                    'shape_mosaic'} <= labels, labels
            assert {'polar_twist', 'brushed_steel', 'mosaic_grout', 'chain_mail', 'carbon_fiber', 'herringbone', 'stipple', 'line_wave', 'rosette_tiles', 'ascii_mono'} <= labels, labels
            assert {'flag_wave', 'page_curl', 'cushion', 'triangular_facets', 'hex_relief', 'wood_rings', 'crosshatch', 'scratchboard', 'plotter_paths', 'constellation', 'pinwheel_tiles', 'flip_discs', 'aperture_tiles', 'lcd_cells', 'zipper_rows'} <= labels, labels
            assert {'steam_veil', 'knife_cuts', 'luggage_tags', 'heartbeat', 'sonogram', 'handheld', 'damage_flash', 'binary_stream', 'syntax_highlight', 'byte_blocks', 'data_packets'} <= labels, labels
            assert {'logic_gates', 'fiber_optics', 'spell_circle', 'microchip', 'dragon_embers'} <= labels, labels
            assert {'fireworks', 'explosion', 'glass_break', 'shockwave', 'confetti_burst',
                    'glitter_burst', 'lens_flash',
                    'paper_tear', 'pixel_scatter', 'sticker_peel', 'tile_reveal',
                    'prism_split'} <= labels, labels
            assert {'tensor_planes', 'respawn_dither', 'voxel_relief', 'braided_stream', 'op_checker', 'candy_stripes', 'neural_paths', 'chromatic_rings', 'speed_boost'} <= labels, labels
            assert {'burning_fire','smoke','lightning','growing_vines'} <= labels, labels
            assert {'water_stream','money_flow','lava_stream','sketched_border','god_rays','speed_lines','glitch_border','police_tape','neon_tube'} <= labels, labels
            assert 'marker_outline' in labels, labels
            assert {'blur', 'film_burn', 'starburst_glow'} <= labels, labels
            print('PASS animated source filter completion', flush=True)
            point = position(text, 'spiral_transition')
            point['character'] = text.splitlines()[point['line']].index('.transitions.') + len('.transitions.')
            completion = server.request('textDocument/completion', {
                'textDocument': {'uri': uri}, 'position': point,
                'context': {'triggerKind': 2, 'triggerCharacter': '.'}})
            items = completion.get('items', []) if isinstance(completion, dict) else completion or []
            labels = {item['label'] for item in items}
            assert {'fade', 'wipe', 'disc', 'stripes', 'zoom', 'honeycomb', 'vortex',
                    'pixel', 'diamond', 'golden', 'melt', 'ink', 'ripple', 'aperture',
                    'voronoi', 'contour', 'dots', 'noise', 'luma', 'wind', 'grid_flip',
                    'page_curl', 'glitch', 'shatter', 'sand', 'ribbons',
                    'weave', 'zipper', 'brush', 'cube', 'tear', 'curtain', 'frost', 'waterline',
                    'crt', 'shuffle', 'film_strip', 'jigsaw',
                    'pinwheel', 'accordion', 'raindrop', 'smoke', 'cross_zoom', 'scanline', 'hex_flip', 'roller',
                    'burn_away', 'lightning', 'radar', 'shred', 'chevron', 'liquid', 'halftone', 'petals'} <= labels, labels
            print('PASS transition completion', flush=True)
            items = server.diagnostics.get(uri, [])
            deadline = time.monotonic() + 15
            while not any(d.get('code') == 'param-type-mismatch' for d in items) and time.monotonic() < deadline:
                server.pump()
                items = server.diagnostics.get(uri, [])
            for marker, code in [('missing_ref', 'undefined-field'), ('require_number(inferred_camera)', 'param-type-mismatch')]:
                row = next(i for i,line in enumerate(text.splitlines()) if marker in line)
                assert any(d['range']['start']['line'] == row and d.get('code') == code for d in items), items
            for marker, code in (
                ('invalid_blur', 'assign-type-mismatch'),
                ('invalid_effect_name', 'undefined-field'),
                ('invalid_burn', 'assign-type-mismatch'),
                ('invalid_background', 'assign-type-mismatch'),
                ('invalid_graphic', 'assign-type-mismatch'),
                ('invalid_transition_style', 'assign-type-mismatch'),
                ('missing_button_part', 'undefined-field'),
            ):
                row = position(text, marker)['line']
                assert any(d['range']['start']['line'] == row and d.get('code') == code for d in items), (marker, items)
            for marker in ('blur_effect', 'burn_effect', 'shader_background', 'generated_graphic',
                           'transition_style', 'transition_duration', 'button_face',
                           'keyboard_label', 'keyboard_bounds', 'timeline'):
                row = position(text, marker)['line']
                assert not any(d['range']['start']['line'] == row for d in items), (marker, items)
            for marker in ('keycap:click', 'tabs:animate_to', 'timeline:animate_to'):
                row = next(i for i, line in enumerate(text.splitlines()) if marker in line)
                assert not any(d['range']['start']['line'] == row for d in items), (marker, items)
            assert not any(d.get('code') == 'syntax-check' for d in items), items
            assert not any(d.get('code') == 'missing-fields' for d in items), items
            header_row = position(text, 'window_header')['line']
            assert not any(d.get('code') == 'undefined-field' and d['range']['start']['line'] == header_row for d in items), items
            for marker in ('inferred_family:animate', 'inferred_organization:animate',
                           'inferred_mind:collapse', 'inferred_bracket:advance',
                           'inferred_schema:highlight', 'inferred_dependency:highlight_dependencies',
                           'inferred_decision:select_path', 'inferred_fish:animate'):
                row = next(i for i,line in enumerate(text.splitlines()) if marker in line)
                assert not any(d.get('code') == 'undefined-field' and d['range']['start']['line'] == row for d in items), items
            print('PASS diagnostics and source positions', flush=True)
            updated = text.replace("ref='orbit'", "ref='orbit_new'").replace('children.orbit', 'children.orbit_new')
            server.notify('textDocument/didChange', {'textDocument': {'uri': uri, 'version': 2},
                                                   'contentChanges': [{'text': updated}]})
            hover = server.request('textDocument/hover', {'textDocument': {'uri': uri},
                                                         'position': position(updated, 'orbit_camera')})
            assert 'Layercake.Camera' in json.dumps(hover), hover
            print('PASS ref rename after edit', flush=True)
        finally:
            server.close()
            if artifacts:
                shutil.copytree(workspace, artifacts, dirs_exist_ok=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--server', default=os.environ.get('LUA_LANGUAGE_SERVER', 'lua-language-server'))
    parser.add_argument('--without-plugin', action='store_true')
    parser.add_argument('--artifacts', type=Path)
    parser.add_argument('--addon', type=Path, default=ADDON)
    args = parser.parse_args()
    ADDON = args.addon.resolve()
    run(args.server, not args.without_plugin, args.artifacts)
