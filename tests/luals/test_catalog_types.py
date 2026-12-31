#!/usr/bin/env python3
"""Exercise the typed component catalog through the installed addon."""

import argparse
from pathlib import Path
import tempfile
import time

from test_addon import Server


SOURCE = """return Layercake.composition {
  setup = function(scene)
    local button = scene.add:button {variant = 'raised', text = 'Start'}
    button:set_state {pressed = true}
    button:click(scene, {press_duration = 0.1})
    local chart = scene.add.charts:line_chart {line_width = 3, values = {1, 2, 3}}
    chart:set_state {values = {4, 5, 6}}
    local subscriber = scene.add:subscriber_alert {months = 3}
    subscriber:set_state {months = 4}
    subscriber.parts.months:show(true)
    Layercake.components.donation_alert(scene, {amount = 12})
    Layercake.components.with_theme {}.raid_alert(scene, {viewers = 24})
    scene.add:text_on_path {text = 'Orbit', preset = 'circle'}:set_state {offset = 5}
    scene:text_entrance {text = 'Title', style = Layercake.text_entrance.center_fold {fold_angle = 45}}
    scene.add:short_video {content = function(slot, width, height)
      slot:rectangle {width = width, height = height}
    end}
    Layercake.components.with_theme {accent = '#ff00ff'}.button(scene, {text = 'Cancel'})
    scene.add:button {variant = 'nonexistent'} -- invalid
    button:set_state('nonexistent') -- invalid
    button:click(scene, {press_duration = 'slow'}) -- invalid
    scene.add.charts:line_chart {line_width = 'wide'} -- invalid
    chart:set_state {line_width = 'wide'} -- invalid
    Layercake.components.button(scene, {variant = 'nonexistent'}) -- invalid
  end,
}
"""


def run(executable):
    with tempfile.TemporaryDirectory(prefix='layercake-catalog-luals-') as directory:
        workspace = Path(directory)
        source = workspace / 'catalog.lua'
        source.write_text(SOURCE)
        uri = source.as_uri()
        server = Server(executable, workspace)
        try:
            server.notify('textDocument/didOpen', {'textDocument': {
                'uri': uri, 'languageId': 'lua', 'version': 1, 'text': SOURCE}})
            deadline = time.monotonic() + 20
            while uri not in server.diagnostics and time.monotonic() < deadline:
                server.pump()
            assert uri in server.diagnostics, 'No LuaLS diagnostics published'
            diagnostics = server.diagnostics[uri]
            relevant = {'assign-type-mismatch', 'param-type-mismatch',
                        'undefined-field', 'missing-fields', 'redundant-parameter', 'syntax-check'}
            lines = {diagnostic['range']['start']['line'] + 1 for diagnostic in diagnostics
                     if diagnostic.get('code') in relevant}
            expected = {line for line, text in enumerate(SOURCE.splitlines(), 1)
                        if text.endswith('-- invalid')}
            assert lines == expected, diagnostics
            print('PASS component constructor options, action methods, and themed registry')
        finally:
            server.close()


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--server', default='lua-language-server')
    run(parser.parse_args().server)
