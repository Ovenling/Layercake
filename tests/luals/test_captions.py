#!/usr/bin/env python3
"""Exercise subtitle animation options and enums through the real LuaLS."""
import argparse
import json
from pathlib import Path
import tempfile
import time
from test_addon import Server
from test_keyboard_api import position


def run(executable, artifacts=None):
    text = Path(__file__).with_name('captions.lua').read_text()
    observed = {}
    with tempfile.TemporaryDirectory(prefix='layercake-captions-luals-') as directory:
        root = Path(directory)
        source = root / 'probe.lua'
        source.write_text(text)
        uri = source.as_uri()
        server = Server(executable, root)
        try:
            server.notify('textDocument/didOpen', {'textDocument': {
                'uri': uri, 'languageId': 'lua', 'version': 1, 'text': text}})
            deadline = time.monotonic() + 20
            while uri not in server.diagnostics and time.monotonic() < deadline:
                server.pump()
            diagnostics = server.diagnostics[uri]
            observed['diagnostics'] = diagnostics
            for marker in ('direct_options', 'component_options', 'native_options'):
                point = position(text, marker)
                point['character'] = text.splitlines()[point['line']].index('{}') + 1
                result = server.request('textDocument/completion', {
                    'textDocument': {'uri': uri}, 'position': point, 'context': {'triggerKind': 1}})
                observed[marker] = result
                items = result.get('items', []) if isinstance(result, dict) else result or []
                labels = {item['label'].split('=')[0].strip().rstrip('?') for item in items}
                assert {'word_animation', 'rise_distance', 'rise_duration', 'unspoken_opacity'} <= labels, (marker, labels)
            for marker in ('direct_mode', 'component_mode', 'native_mode'):
                point = position(text, marker)
                point['character'] = text.splitlines()[point['line']].index("''") + 1
                result = server.request('textDocument/completion', {
                    'textDocument': {'uri': uri}, 'position': point, 'context': {'triggerKind': 1}})
                observed[marker] = result
                items = result.get('items', []) if isinstance(result, dict) else result or []
                labels = {item['label'].strip('"\'') for item in items}
                assert {'none', 'rise'} <= labels, (marker, labels)
            errors = {'assign-type-mismatch', 'param-type-mismatch', 'undefined-field', 'missing-fields', 'syntax-check'}
            for marker in ('bad_direct', 'bad_component', 'bad_native', 'bad_state'):
                row = position(text, marker)['line']
                assert any(d['range']['start']['line'] == row and d.get('code') in errors for d in diagnostics), (marker, diagnostics)
            for marker in ('direct', 'component', 'native', 'offset', 'reactive'):
                row = position(text, marker)['line']
                assert not any(d['range']['start']['line'] == row and d.get('code') in errors for d in diagnostics), (marker, diagnostics)
            assert not any(d.get('code') == 'syntax-check' for d in diagnostics), diagnostics
            print('PASS caption constructor, component and native track fields, enums, reactive state and invalid option diagnostics')
        finally:
            server.close()
            if artifacts:
                artifacts.mkdir(parents=True, exist_ok=True)
                (artifacts / 'observations.json').write_text(json.dumps(observed, indent=2) + '\n')


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--server', default='lua-language-server')
    parser.add_argument('--artifacts', type=Path)
    args = parser.parse_args()
    run(args.server, args.artifacts)
