#!/usr/bin/env python3
"""Exercise core authoring contracts through LuaLS."""
import argparse
from pathlib import Path
import tempfile
import time

from test_addon import Server
from test_keyboard_api import position


def run(executable):
    text = Path(__file__).with_name('core_api.lua').read_text()
    with tempfile.TemporaryDirectory(prefix='layercake-core-luals-') as directory:
        workspace = Path(directory)
        source = workspace / 'core_api.lua'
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
            warnings = {d['range']['start']['line'] for d in diagnostics if d.get('severity', 1) <= 2}
            expected = {line for line, code in enumerate(text.splitlines()) if code.endswith('-- diagnostic')}
            assert warnings == expected, diagnostics
            for name, kinds in [('edit', ('Layercake.Edit',)), ('label', ('Layercake.Text',)),
                                ('sampled_number', (': number',)), ('sampled_coordinate', (': number', ': integer')),
                                ('camera', ('Layercake.Camera',)), ('particles', ('Layercake.Clip',)),
                                ('emitter_particles', ('Layercake.Group',))]:
                hover = server.request('textDocument/hover', {
                    'textDocument': {'uri': uri}, 'position': position(text, name)})
                assert any(kind in str(hover) for kind in kinds), (name, hover)
            print('PASS edit callbacks and refs, reactive values, placement helpers, 3D options and particle overloads',
                  flush=True)
        finally:
            server.close()


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--server', default='lua-language-server')
    run(parser.parse_args().server)
