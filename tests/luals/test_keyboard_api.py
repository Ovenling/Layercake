#!/usr/bin/env python3
"""Verify keyboard press mixed tables through LuaLS's real LSP protocol."""
import argparse
import json
import re
from pathlib import Path
import shutil
import tempfile
import time

from test_addon import Server


def position(text, name):
    for row, line in enumerate(text.splitlines()):
        match = re.search(r'\blocal\s+' + re.escape(name) + r'\b', line)
        if match:
            return {'line': row, 'character': line.index(name) + 1}
    raise ValueError(name)


def run(executable, plugin, artifacts=None):
    text = (Path(__file__).parent / 'keyboard_api.lua').read_text()
    observations = {}
    with tempfile.TemporaryDirectory(prefix='layercake-keyboard-luals-') as directory:
        workspace = Path(directory)
        source = workspace / 'keyboard_api.lua'
        source.write_text(text)
        server = Server(executable, workspace, plugin)
        uri = source.as_uri()
        try:
            server.notify('textDocument/didOpen', {'textDocument': {
                'uri': uri, 'languageId': 'lua', 'version': 1, 'text': text}})
            deadline = time.monotonic() + 15
            while uri not in server.diagnostics and time.monotonic() < deadline:
                server.pump()
            assert uri in server.diagnostics, 'No LuaLS diagnostics published'
            diagnostics = server.diagnostics[uri]
            observations['diagnostics'] = diagnostics
            # Virtual indices must not change the implicit numbering of later
            # expressions, or truncate a final call/vararg's multiple values.
            expression_rows = {position(text, marker)['line'] for marker in [
                'mixed_expression', 'expression_first', 'mixed_tail_call', 'mixed_parenthesized_call', 'mixed_varargs']}
            unexpected = [d for d in diagnostics if d['range']['start']['line'] in expression_rows
                          and d.get('code') in {'duplicate-index', 'assign-type-mismatch',
                                                'param-type-mismatch', 'missing-fields'}]
            assert not unexpected, unexpected
            print('PASS keyboard expression and multi-return semantics', flush=True)
            for marker, expected in [('inferred_at', 'number'),
                                     ('inferred_duration', 'number'),
                                     ('inferred_key', 'Layercake.KeyboardKey'),
                                     ('keyboard', 'Layercake.KeyboardVisualizer')] + (
                                         [('component_parent', 'Layercake.KeyboardVisualizer')] if plugin else []):
                hover = server.request('textDocument/hover', {
                    'textDocument': {'uri': uri}, 'position': position(text, marker)})
                observations[marker + '-hover'] = hover
                assert expected in json.dumps(hover), (marker, expected, hover)
                print('PASS keyboard hover', marker, flush=True)
            for marker in ['completion_fields', 'constructor_completion_fields',
                           'completion_keys', 'constructor_completion_keys',
                           'completion_explicit_key', 'completion_second_key', 'completion_const_key',
                           'completion_const_list', 'completion_options', 'static_completion_keys',
                           'themed_completion_keys', 'sequence_completion_keys',
                           'component_completion_keys', 'global_component_completion_keys', 'component_themed_completion_keys',
                           *(['component_completion_fields'] if plugin else []),
                           'returned_component_keys', 'component_returned_keys',
                           'unrelated_completion_keys', 'unrelated_constructor_keys', 'unsupported_dot_keys',
                           'unsupported_expression_keys', 'unsupported_tailcall_keys']:
                point = position(text, marker)
                line = text.splitlines()[point['line']]
                fields = marker.endswith('fields')
                point['character'] = line.index('}') if fields else line.index("''") + 1
                completion = server.request('textDocument/completion', {
                    'textDocument': {'uri': uri}, 'position': point,
                    'context': {'triggerKind': 1}})
                observations[marker] = completion
                items = completion.get('items', []) if isinstance(completion, dict) else completion or []
                if fields:
                    labels = {item['label'].split('=')[0].strip().rstrip('?') for item in items}
                    assert {'at', 'duration'} <= labels and 'keys' not in labels, labels
                else:
                    # Distinguish actual enum suggestions from LuaLS's plain word fallback.
                    labels = {item['label'].strip("'\"") for item in items if item.get('kind') == 20}
                    if marker.startswith(('unrelated_', 'unsupported_')):
                        assert not labels, (marker, labels)
                    elif plugin or marker == 'completion_explicit_key' or labels:
                        expected = {'Control', 'C', 'RightControl', 'Left', 'backtick', 'minus',
                                    'equals', 'plus', 'left_bracket', 'right_bracket', 'backslash',
                                    'semicolon', 'apostrophe', 'comma', 'period', 'slash', 'NumpadPlus',
                                    'NumpadMinus', 'NumpadMultiply', 'NumpadDivide', 'NumpadDecimal'}
                        assert expected <= labels, labels
                        assert not {'KeyC', 'ControlLeft', 'ArrowLeft'} & labels, labels
                        assert all(re.fullmatch(r'[A-Za-z0-9_]+', label) for label in labels), labels
                        for item in items:
                            if item.get('kind') == 20 and item['label'] in {
                                    "'Control'", "'backslash'", "'apostrophe'", "'plus'", "'NumpadPlus'"}:
                                edit = item['textEdit']
                                assert edit['range'] == {
                                    'start': {'line': point['line'], 'character': line.index("''")},
                                    'end': {'line': point['line'], 'character': line.index("''") + 2},
                                }, (marker, edit)
                                assert edit['newText'] == item['label'], (marker, edit)
                    else:
                        # LuaLS 3.19.1 resolves mixed-table index types for diagnostics and
                        # hover, but positional string completion only follows array types.
                        print('LIMITATION positional key enum completion', marker, flush=True)
                print('PASS keyboard completion', marker, flush=True)
            type_errors = {'assign-type-mismatch', 'param-type-mismatch'}
            for marker in ['bad_at', 'bad_duration', 'bad_key', 'bad_value',
                           'bad_component_key', 'bad_punctuation_key', 'bad_numpad_symbol',
                           'constructor_bad_at', 'constructor_bad_duration',
                           'constructor_bad_key', 'constructor_bad_value'] + (['component_bad_key', 'component_bad_duration'] if plugin else []):
                row = position(text, marker)['line']
                found = [d for d in diagnostics if d['range']['start']['line'] == row
                         and d.get('code') in type_errors]
                assert found, (marker, diagnostics)
                original_line = text.splitlines()[row]
                if marker.endswith(('at', 'duration')):
                    bad_literal = 'duration' if marker.endswith('duration') else 'at'
                    start = original_line.index(bad_literal + ' =', original_line.index('{'))
                else:
                    bad_literal = next(token for token in ["'NotAKey'", "'KeyC'", "'/'", "'Numpad+'", '42', 'false']
                                       if token in original_line)
                    start = original_line.index(bad_literal)
                assert any(start <= d['range']['start']['character'] < start + len(bad_literal)
                           and d['range']['end']['character'] <= start + len(bad_literal)
                           for d in found), (marker, found)
                print('PASS keyboard diagnostic', marker, flush=True)
            for marker in ['missing_at', 'constructor_missing_at'] + (['component_missing_at'] if plugin else []):
                row = position(text, marker)['line']
                assert any(d['range']['start']['line'] == row and d.get('code') == 'missing-fields'
                           for d in diagnostics), (marker, diagnostics)
                print('PASS keyboard required field', marker, flush=True)
            good_rows = {position(text, marker)['line'] for marker in [
                'default_press', 'held_modifier', 'word_press', 'plus_press', 'keyboard', 'keyboard_explicit', 'component_valid']}
            good_rows.update(range(position(text, 'keyboard')['line'],
                                   position(text, 'constructor_bad_at')['line']))
            assert not any(d['range']['start']['line'] in good_rows and
                           d.get('code') in type_errors | {'missing-fields', 'undefined-field'}
                           for d in diagnostics), diagnostics
            assert not any(d.get('code') == 'syntax-check' for d in diagnostics), diagnostics
            # Exercise a literal single quote while the user is still typing,
            # without requiring the editor to have inserted the closing quote.
            for version, partial in enumerate([
                "---@type Layercake.KeyboardPress\nlocal editing_press <const> = {at = .5, '",
                "local M = Layercake\nreturn M.composition {setup = function(scene)\n"
                "scene.add:keyboard_visualizer {presses = {{at = .5, '",
            ], start=2):
                server.notify('textDocument/didChange', {'textDocument': {'uri': uri, 'version': version},
                    'contentChanges': [{'text': partial}]})
                row = len(partial.splitlines()) - 1
                line = partial.splitlines()[-1]
                completion = server.request('textDocument/completion', {
                    'textDocument': {'uri': uri},
                    'position': {'line': row, 'character': len(line)},
                    'context': {'triggerKind': 1}})
                observations['unfinished-' + str(version)] = {'source': partial, 'completion': completion}
                items = completion.get('items', []) if isinstance(completion, dict) else completion or []
                enums = {item['label']: item for item in items if item.get('kind') == 20}
                if plugin:
                    expected = {"'Control'", "'C'", "'backslash'", "'apostrophe'", "'semicolon'",
                                "'slash'", "'plus'", "'NumpadPlus'"}
                    assert expected <= enums.keys(), enums
                    assert all(re.fullmatch(r"'[A-Za-z0-9_]+'", label) for label in enums), enums
                    for name in expected:
                        edit = enums[name]['textEdit']
                        assert edit['range'] == {
                            'start': {'line': row, 'character': len(line) - 1},
                            'end': {'line': row, 'character': len(line)},
                        }, edit
                        assert edit['newText'] == name, edit
                    print('PASS keyboard unfinished quote', version, flush=True)
                else:
                    assert not enums, enums
            assert source.read_text() == text, 'The addon modified the user source file'
            print('PASS keyboard constructors (plugin=' + str(plugin) + ')', flush=True)
        finally:
            server.close()
            if artifacts:
                artifacts.mkdir(parents=True, exist_ok=True)
                (artifacts / 'observations.json').write_text(json.dumps(observations, indent=2))
                shutil.copytree(workspace, artifacts, dirs_exist_ok=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--server', default='lua-language-server')
    parser.add_argument('--artifacts', type=Path)
    args = parser.parse_args()
    for enabled in (True, False):
        run(args.server, enabled,
            args.artifacts / ('plugin' if enabled else 'no-plugin') if args.artifacts else None)
