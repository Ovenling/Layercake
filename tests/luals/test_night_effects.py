#!/usr/bin/env python3
"""Exercise retained component types and nested child inference in LuaLS."""
import argparse
import json
from pathlib import Path
import tempfile
import time

from test_addon import Server
from test_keyboard_api import position


def run(executable):
    text = Path(__file__).with_name('night_effects.lua').read_text()
    with tempfile.TemporaryDirectory(prefix='layercake-night-luals-') as directory:
        workspace = Path(directory)
        source = workspace / 'probe.lua'
        source.write_text(text)
        uri = source.as_uri()
        server = Server(executable, workspace)
        try:
            server.notify('textDocument/didOpen', {'textDocument': {
                'uri': uri, 'languageId': 'lua', 'version': 1, 'text': text,
            }})
            deadline = time.monotonic() + 20
            while uri not in server.diagnostics and time.monotonic() < deadline:
                server.pump()
            assert uri in server.diagnostics, 'LuaLS did not publish diagnostics'
            diagnostics = server.diagnostics[uri]
            errors = {'assign-type-mismatch', 'param-type-mismatch', 'undefined-field', 'missing-fields', 'syntax-check'}
            error_rows = {d['range']['start']['line'] for d in diagnostics if d.get('code') in errors}
            invalid = ('bad_speed', 'bad_patch', 'bad_layout', 'bad_part', 'bad_style_option')
            assert error_rows == {position(text, marker)['line'] for marker in invalid}, diagnostics

            types = {
                'width': 'number', 'front': 'Layercake.Path', 'sign': 'Layercake.Text',
                'baseline': 'number', 'chunk': 'Layercake.Path', 'rows': 'integer',
                'ink': 'Layercake.Path', 'lens': 'Layercake.Path', 'readout': 'Layercake.Text',
                'glyph': 'Layercake.Path', 'path_length': 'number',
                'font_size': 'integer',
            }
            for marker, kind in types.items():
                hover = server.request('textDocument/hover', {
                    'textDocument': {'uri': uri}, 'position': position(text, marker),
                })
                assert f'{marker}: {kind}' in json.dumps(hover), (marker, hover)

            point = position(text, 'city_options')
            point['character'] = text.splitlines()[point['line']].index('}')
            completion = server.request('textDocument/completion', {
                'textDocument': {'uri': uri}, 'position': point, 'context': {'triggerKind': 1},
            })
            items = completion.get('items', []) if isinstance(completion, dict) else completion or []
            labels = {item['label'].split('=')[0].strip().rstrip('?') for item in items}
            assert {'ref', 'children', 'width', 'speed', 'buildings'} <= labels, labels
            print('PASS recent component options, reactive state, parts, layout and nested child refs', flush=True)
        finally:
            server.close()


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--server', default='lua-language-server')
    run(parser.parse_args().server)
