#!/usr/bin/env python3
"""Check retained workshop options with the real LuaLS."""
import argparse
import json
from pathlib import Path
import tempfile
import time
from test_addon import Server
from test_keyboard_api import position

FIELDS = {
    'mechanical_odometer': ({'digits', 'fractional_digits', 'from', 'to'}, {'from', 'to'}),
    'tally_marks': ({'count', 'capacity', 'columns'}, {'count', 'mark_color'}),
    'burning_fuse': ({'path', 'spark_count', 'burn_duration'}, {'intensity', 'burst_duration'}),
}

def run(executable, artifacts=None):
    text = Path(__file__).with_name('motion_workshop.lua').read_text()
    observations = {}
    with tempfile.TemporaryDirectory(prefix='layercake-workshop-luals-') as directory:
        workspace = Path(directory)
        source = workspace / 'probe.lua'
        source.write_text(text)
        server = Server(executable, workspace, True)
        uri = source.as_uri()
        try:
            server.notify('textDocument/didOpen', {'textDocument': {
                'uri': uri, 'languageId': 'lua', 'version': 1, 'text': text}})
            deadline = time.monotonic() + 20
            while uri not in server.diagnostics and time.monotonic() < deadline:
                server.pump()
            assert uri in server.diagnostics, 'No LuaLS diagnostics published'
            diagnostics = server.diagnostics[uri]
            observations['diagnostics'] = diagnostics
            errors = {'assign-type-mismatch', 'param-type-mismatch', 'missing-fields', 'undefined-field', 'syntax-check'}
            for name, (options, state) in FIELDS.items():
                point = position(text, name)
                hover = server.request('textDocument/hover', {
                    'textDocument': {'uri': uri}, 'position': point})
                kind = ''.join(word.capitalize() for word in name.split('_'))
                assert 'Layercake.' + kind in json.dumps(hover), (name, hover)
                assert not any(d['range']['start']['line'] == point['line'] and d.get('code') in errors
                               for d in diagnostics), (name, diagnostics)
                for prefix, expected in [('completion_', options | {'width', 'height', 'at', 'duration'}),
                                         ('state_', state | {'progress', 'x', 'opacity'})]:
                    target = position(text, prefix + name)
                    target['character'] = text.splitlines()[target['line']].index('}')
                    completion = server.request('textDocument/completion', {
                        'textDocument': {'uri': uri}, 'position': target, 'context': {'triggerKind': 1}})
                    observations[prefix + name] = completion
                    items = completion.get('items', []) if isinstance(completion, dict) else completion or []
                    labels = {i['label'].split('=')[0].strip().rstrip('?') for i in items}
                    assert expected <= labels, (name, prefix, expected, labels)
                    if prefix == 'state_':
                        assert not {'width', 'height', 'font_size'} & labels, (name, labels)
                print('PASS workshop constructor, options and state:', name, flush=True)
            for marker in ['bad_count', 'bad_tally', 'bad_path']:
                row = position(text, marker)['line']
                assert any(d['range']['start']['line'] == row and d.get('code') in errors
                           for d in diagnostics), (marker, diagnostics)
            assert not any(d.get('code') == 'syntax-check' for d in diagnostics), diagnostics
            print('PASS workshop invalid option diagnostics', flush=True)
        finally:
            server.close()
            if artifacts:
                artifacts.mkdir(parents=True, exist_ok=True)
                (artifacts / 'observations.json').write_text(json.dumps(observations, indent=2) + '\n')


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--server', default='lua-language-server')
    parser.add_argument('--artifacts', type=Path)
    args = parser.parse_args()
    run(args.server, args.artifacts)
