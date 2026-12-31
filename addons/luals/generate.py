#!/usr/bin/env python3
"""Generate constructor declarations and plugin metadata from the embedded API.

The generated files are shipped; neither LuaLS nor installed Layercake needs
Python. --check detects registry drift in CI.
"""
import argparse
from pathlib import Path
import re

from component_parts import COMPONENT_INHERITED_METHODS, COMPONENT_LAYOUTS, COMPONENT_PARTS
from effect_annotations import generate_effect_annotations, generate_transition_annotations

ROOT = Path(__file__).resolve().parents[2]
OUT = Path(__file__).parent / 'layercake'


def pascal(name):
    return ''.join(word.capitalize() for word in name.split('_'))


MOTION_PROP_NAMES = (
    'gesture_demonstrator', 'keyboard_visualizer', 'voice_note',
    'paper_shredder', 'playing_card_hand', 'dice_roll', 'galton_board',
    'coin_flip', 'prize_wheel', 'radar_scope', 'git_graph',
    'mechanical_odometer', 'tally_marks', 'burning_fuse',
    'poker_chip_stacks', 'balloon_cluster', 'megaphone',
)

ANIMATED_OBJECT_NAMES = (
    'espresso_machine', 'stand_mixer', 'simmering_pot', 'toaster', 'kitchen_scale',
    'instant_camera', 'typewriter', 'rubber_stamp', 'seismograph', 'record_player',
    'cassette_deck', 'reel_projector', 'clapperboard', 'metronome', 'newtons_cradle',
    'ferris_wheel',
    'desk_fan', 'transistor_radio', 'dot_matrix_printer',
)

UI_COMPONENTS = (
    'app_dock', 'token_input', 'reorderable_list',
    'swipe_actions', 'collaborative_cursors', 'video_timeline',
    'radial_menu', 'variable_font_inspector', 'spreadsheet_autofill',
    'date_range_picker', 'drag_to_schedule',
)

KINETIC_TYPE_NAMES = (
    'RadarText', 'OrbitRings', 'GlintText', 'MirrorTitle', 'OutlineTunnel',
    'CounterpointType', 'SpiralText', 'TypeMosaic', 'BeatReplace', 'PixelCrash',
    'ZipperTitle', 'TraceTitle', 'TypeShuttle', 'SplitHeadline', 'SplitCaption',
    'OutlineOffset',
)

NIGHT_STATEFUL_EFFECT_NAMES = (
    'neon_city', 'lane_flow', 'speed_ribbons', 'road_reflections',
    'overhead_lanes', 'sign_parallax', 'heart_lamps', 'wheel_glint',
    'swing_charm', 'rearview_mirror', 'dash_indicators', 'chrome_insignia',
)

NIGHT_EFFECT_NAMES = (
    'caption_relay', 'lyric_duet', 'star_punctuation', 'lyric_handoff',
    'defocus_exit', 'syllable_stutter', 'credit_lockup',
    'lens_ghosts', 'bokeh_drift', 'phosphor_title',
    *NIGHT_STATEFUL_EFFECT_NAMES,
)

CONSTRUCTOR_OPTION_TYPES = {
    **{name: f'Layercake.{pascal(name)}Options' for name in UI_COMPONENTS},
    **{name: 'Layercake.AnimatedObjectOptions' for name in ANIMATED_OBJECT_NAMES},
    'radar_text': 'Layercake.RadarTextOptions',
    'orbit_rings': 'Layercake.OrbitRingsOptions',
    'glint_text': 'Layercake.GlintTextOptions',
    'mirror_title': 'Layercake.MirrorTitleOptions',
    'outline_tunnel': 'Layercake.OutlineTunnelOptions',
    'counterpoint_type': 'Layercake.CounterpointTypeOptions',
    'spiral_text': 'Layercake.SpiralTextOptions',
    'type_mosaic': 'Layercake.TypeMosaicOptions',
    'beat_replace': 'Layercake.BeatReplaceOptions',
    'pixel_crash': 'Layercake.PixelCrashOptions',
    'zipper_title': 'Layercake.ZipperTitleOptions',
    'trace_title': 'Layercake.TraceTitleOptions',
    'type_shuttle': 'Layercake.TypeShuttleOptions',
    'split_headline': 'Layercake.SplitHeadlineOptions',
    'split_caption': 'Layercake.SplitCaptionOptions',
    'outline_offset': 'Layercake.OutlineOffsetOptions',
    'text_entrance': 'Layercake.TextEntranceOptions',
    'caption_track': 'Layercake.CaptionTrackOptions',
    'speed_gauge': 'Layercake.SpeedGaugeOptions',
    'hourglass': 'Layercake.HourglassOptions',
    'dashed_outline': 'Layercake.DashedOutlineComponentOptions',
    'battery_indicator': 'Layercake.BatteryIndicatorOptions',
    'connector': 'Layercake.ConnectorComponentOptions',
    'sequence': 'Layercake.SequenceOptions',
    'speech_balloon': 'Layercake.SpeechBalloonOptions',
    'youtube_subscribe': 'Layercake.YoutubeControlOptions',
    'youtube_like': 'Layercake.YoutubeControlOptions',
    'youtube_notifications': 'Layercake.YoutubeControlOptions',
    'youtube_action_bar': 'Layercake.YoutubeActionBarOptions',
    **{name: f'Layercake.{pascal(name)}Options' for name in (*MOTION_PROP_NAMES, *NIGHT_EFFECT_NAMES)},
}
COMPONENT_OPTION_TYPES = {pascal(name): options for name, options in CONSTRUCTOR_OPTION_TYPES.items()}

NATIVE_OPTION_TYPES = {
    'group': 'GroupOptions', 'rectangle': 'RectangleOptions', 'ellipse': 'EllipseOptions',
    'text': 'TextOptions', 'path': 'PathOptions', 'line': 'LineOptions',
    'polygon': 'PolygonOptions', 'image': 'ImageOptions',
    'shader': 'ShaderOptions', 'mask': 'MaskOptions', 'boolean': 'BooleanOptions',
    'star': 'StarOptions', 'clip': 'ClipOptions', 'rich_text': 'RichTextOptions',
    'video': 'VideoOptions', 'annotation': 'AnnotationOptions', 'vector': 'VectorOptions',
    'lottie': 'AnimatedAssetOptions', 'animated_image': 'AnimatedAssetOptions',
    'media': 'MediaOptions', 'code': 'CodeOptions', 'shadertoy': 'ShaderToyOptions',
}
SPATIAL_OPTION_TYPES = {
    'scene': 'Scene3DOptions', 'group': 'Group3DOptions', 'mesh': 'MeshOptions',
    'model': 'ModelOptions', 'light': 'LightOptions', 'camera': 'CameraOptions',
    'sequence': 'Sequence3DOptions',
}
REQUIRED_OPTIONS = {
    'sequence', 'video', 'media', 'vector', 'lottie', 'animated_image',
    'annotation', 'text_entrance', 'text_on_path', 'line',
}

# Shared component helpers install set_state outside the literal builder body,
# so the method scanner cannot discover these inherited methods or their types.
COMPONENT_STATE_TYPES = {
    **{pascal(name): f'Layercake.{pascal(name)}State' for name in UI_COMPONENTS},
    **{pascal(name): 'Layercake.AnimatedObjectState' for name in ANIMATED_OBJECT_NAMES},
    'CaptionTrack': 'Layercake.CaptionTrackState',
    'SpeedGauge': 'Layercake.SpeedGaugeState',
    'Hourglass': 'Layercake.HourglassState',
    'DashedOutline': 'Layercake.DashedOutlineState',
    'BatteryIndicator': 'Layercake.BatteryIndicatorState',
    'TextOnPath': 'Layercake.TextOnPathState',
    'YoutubeActionBar': 'Layercake.YoutubeActionBarState',
    **{pascal(name): f'Layercake.{pascal(name)}State' for name in (*MOTION_PROP_NAMES, *NIGHT_STATEFUL_EFFECT_NAMES)},
}

# These builders share the reactive component helper. Its setter merges
# authoring options and the builder validates that retained topology is stable.
SHARED_STATE_COMPONENTS = {
    'AnalogClock', 'AreaChart', 'AudienceBreakdown', 'AwardRosette', 'BarChart',
    'Barcode', 'BezierEditor', 'BoxPlot', 'BumpChart', 'BurstCallout', 'CalendarHeatmap',
    'CallScreen', 'CameraAperture', 'CandlestickChart', 'Chord', 'ColorWheel',
    'CommentThread', 'ComparisonBars', 'Compass', 'Correlogram',
    'CountdownSticker', 'CreatorList', 'CreditsRoll', 'DataTable', 'DocumentPages',
    'DonationAlert', 'DonutChart', 'DumbbellChart', 'EasingGraph', 'EmojiSlider', 'EngagementHeatmap',
    'ExplodedView', 'FilmCountdown', 'Filmstrip', 'FlameGraph', 'FlipCalendar',
    'FolderFiles', 'FormulaBlock', 'FunnelChart', 'GanttChart', 'Gauge', 'GeometryBoard',
    'GradientLegend', 'HashtagBoard', 'Heatmap', 'Histogram', 'IsometricBlocks',
    'Leaderboard', 'LineChart', 'LinkPreview', 'LollipopChart', 'MarimekkoChart',
    'MathDerivation', 'MathTransform', 'MeasurementOverlay', 'MediaCarousel',
    'MentionChip', 'MetricCard', 'NumberDisplay', 'NumberLine', 'ParallelCoordinates',
    'PinnedComment', 'PolarAreaChart', 'PollResults', 'PopulationPyramid',
    'PostInsights', 'PostingSchedule', 'PriceTag', 'ProgressBar', 'ProgressRing',
    'ProportionBar', 'QuadrantChart', 'QuestionSticker', 'QuizSticker', 'RadarChart', 'RaidAlert',
    'RadialBarChart', 'ReactionBurst', 'ReshareCard', 'ReviewSummary', 'Sankey',
    'ScatterPlot', 'Scoreboard', 'ScrambleText', 'SegmentedDisplay', 'SequenceDiagram',
    'ShortVideo', 'SlopeChart', 'SocialLinkHub', 'SocialPost', 'SocialProfile',
    'Sparkline', 'SpeechBalloon', 'SplitFlapBoard', 'StackedAreaChart', 'StoryHighlights', 'SubscriberAlert',
    'StoryPoll', 'StorySequence', 'StreamGoal', 'Streamgraph', 'SunburstChart',
    'SwimlaneDiagram', 'TargetMeter', 'TernaryPlot', 'TextCylinder', 'TextHighlighter', 'TextOnPath',
    'Thermometer', 'ThreadPost', 'TickerStrip', 'TimeDisplay', 'Treemap', 'TypewriterText',
    'UnitGrid', 'VennDiagram', 'VideoRetention', 'WaterfallChart', 'WordCloud',
}
COMPONENT_PART_TYPES = {
    **COMPONENT_PARTS,
    **{kind: f'Layercake.{kind}Parts' for kind in (
        *(pascal(name) for name in NIGHT_EFFECT_NAMES), *KINETIC_TYPE_NAMES,
        'BatteryIndicator', 'SpeedGauge', 'Hourglass', 'DashedOutline', 'TextEntrance',
        'PokerChipStacks', 'BalloonCluster', 'Megaphone', 'CaptionTrack',
    )},
}
COMPONENT_LAYOUT_TYPES = {
    **{pascal(name): 'Layercake.ComponentDimensions' for name in UI_COMPONENTS},
    **{pascal(name): 'Layercake.ComponentDimensions' for name in ANIMATED_OBJECT_NAMES},
    **COMPONENT_LAYOUTS,
    **{kind: f'Layercake.{kind}Layout' for kind in (
        *KINETIC_TYPE_NAMES, 'YoutubeActionBar', 'PokerChipStacks', 'BalloonCluster',
        'Megaphone', 'CaptionRelay', 'LyricHandoff', 'LensGhosts', 'BokehDrift', 'PhosphorTitle',
    )},
    **{kind: 'Layercake.ComponentDimensions' for kind in (
        *(pascal(name) for name in NIGHT_EFFECT_NAMES if pascal(name) not in (
            'CaptionRelay', 'LyricHandoff', 'LensGhosts', 'BokehDrift', 'PhosphorTitle')),
        'SpeedGauge', 'Hourglass', 'DashedOutline', 'SplitHeadline',
    )},
    **{kind: 'Layercake.InkComponentLayout' for kind in ('StarPunctuation', 'DefocusExit', 'SyllableStutter')},
    **{kind: 'Layercake.FittedTitleLayout' for kind in ('GlintText', 'OutlineTunnel')},
    **{kind: 'Layercake.KineticInkLayout' for kind in ('TraceTitle', 'OutlineOffset')},
}


def component_method(kind, method, parameters, declared):
    result = 'self'
    if method == 'set_state':
        state = 'ResultListState' if kind == 'CommandPalette' else kind + 'State'
        args = f'patch: Layercake.{state}'
    elif method == 'add_skeleton':
        args = 'options: Layercake.SkeletonOptions'
        result = 'Layercake.Skeleton<Layercake.Children, Layercake.Parts>'
    else:
        args = 'stage: Layercake.Node|Layercake.Component'
        if 'ids' in parameters:
            args += ', ids: string[]'
        if 'id' in parameters:
            args += ', id: string'
        options = kind + pascal(method) + 'Options'
        if kind == 'CommandPalette':
            options = 'ResultListAnimateToOptions'
        elif options not in declared:
            options = 'DiagramMotionOptions' if method == 'animate' else 'DiagramHighlightOptions'
        required = method in {'advance', 'animate_to'}
        args += f', timing{"" if required else "?"}: Layercake.{options}'
    return f'fun(self: Layercake.{kind}, {args}): {result}'


def constructor_signature(name, kind, option_index, component, receiver=None, spatial=None):
    self_arg = f'self: Layercake.{receiver}, ' if receiver else 'parent: Layercake.Node|Layercake.Component, '
    result = f'Layercake.{kind}<Layercake.Children' + (', Layercake.Parts' if component else '') + '>'
    if name == 'particles':
        return f'fun({self_arg}options: Layercake.ParticleFieldOptions): Layercake.Clip<Layercake.Children>'
    if name == 'particle_emitter':
        return (f'fun({self_arg}options?: Layercake.ParticleEmitterOptions, '
                'attributes?: Layercake.GroupOptions): Layercake.Group<Layercake.Children>')
    if name == 'captions' and option_index == 2:
        args = 'cues: Layercake.CaptionCue[], attributes?: Layercake.CaptionOptions'
    elif spatial:
        optional = '' if spatial in ('sequence', 'model') else '?'
        args = f'options{optional}: Layercake.{SPATIAL_OPTION_TYPES[spatial]}'
    elif name == 'shadertoy':
        args = 'options: Layercake.ShaderToyOptions|string'
    else:
        option_type = CONSTRUCTOR_OPTION_TYPES.get(name)
        if name in NATIVE_OPTION_TYPES:
            option_type = 'Layercake.' + NATIVE_OPTION_TYPES[name]
        elif option_type is None:
            option_type = f'Layercake.{kind}Options'
        optional = '' if name in REQUIRED_OPTIONS else '?'
        args = f'options{optional}: {option_type}'
    return f'fun({self_arg}{args}): {result}'


def builder_end(text, start):
    """Find named(...)'s end, ignoring quoted text and Lua comments."""
    depth, index = 1, start
    while index < len(text):
        character = text[index]
        comment = text.startswith('--', index)
        long = re.match(r'\[(=*)\[', text[index + 2 if comment else index:])
        if long:
            close = ']' + long.group(1) + ']'
            end = text.find(close, index + len(long.group(0)) + (2 if comment else 0))
            if end == -1:
                raise ValueError('Unclosed Lua long string')
            index = end + len(close)
            continue
        if comment:
            end = text.find('\n', index)
            index = len(text) if end == -1 else end + 1
            continue
        if character in ('"', "'"):
            quote = character
            index += 1
            while index < len(text):
                if text[index] == '\\':
                    index += 2
                elif text[index] == quote:
                    index += 1
                    break
                else:
                    index += 1
            continue
        if character == '(':
            depth += 1
        elif character == ')':
            depth -= 1
            if depth == 0:
                return index
        index += 1
    raise ValueError('Unclosed named(...) builder')


def generate():
    declared = {
        name
        for file in ('component_options.lua', 'component_parts.lua')
        for name in re.findall(r'^---@(?:class|alias) Layercake\.(\w+)', (OUT / 'library' / file).read_text(), re.M)
    }
    source = (ROOT / 'src/lua/modules/node_constructors.lua').read_text()
    two = re.search(r'local two = \{(.*?)\}', source, re.S).group(1)
    native = re.findall(r'(\w+)\s*=\s*true', two)
    node_methods = set(re.findall(r'function Node:(\w+)\(',
        (ROOT / 'src/lua/modules/scene.lua').read_text()))
    namespaces = {'add': {}, 'three_d': {}, 'charts': {}, 'diagrams': {}, 'math': {}}
    registered_components = {}
    for name in native:
        kind = {'sequence': 'Sequence', 'code': 'Code', 'captions': 'RichText',
                'particles': 'Clip', 'particle_emitter': 'Group', 'text_entrance': 'TextEntrance', 'annotation': 'Group',
                'shadertoy': 'Shader', 'media': 'Clip', 'vector': 'Group', 'line': 'Path',
                'lottie': 'Image', 'animated_image': 'Image'}.get(name, pascal(name))
        namespaces['add'][name] = (kind, 2 if name in ('captions', 'particle_emitter') else 1, name == 'text_entrance', [])
    namespaces['three_d']['scene'] = ('Scene3D', 1, False, [])
    for name in ('group', 'mesh', 'model', 'camera', 'light', 'sequence'):
        namespaces['three_d'][name] = ({'group': 'Group3D', 'sequence': 'Sequence3D'}.get(name, pascal(name)), 1, False, [])
    category = {}
    for scope in ('charts', 'diagrams', 'math'):
        body = re.search(scope + r'=\{(.*?)\}', source, re.S).group(1)
        for name in re.findall(r"'([^']+)'", body):
            category[name] = scope
    for path in sorted((ROOT / 'src/lua/modules').glob('*components.lua')):
        text = path.read_text()
        matches = list(re.finditer(r'''named\(\s*["'](\w+)["']''', text))
        for match in matches:
            name = match.group(1)
            end = builder_end(text, match.end())
            body = text[match.end():end]
            methods = dict(re.findall(r'function\s+\w+:(\w+)\(([^)]*)\)', body))
            entry = (pascal(name), 1, True, methods)
            namespaces[category.get(name, 'add')][name] = entry
            registered_components[name] = entry
        if path.name == 'creator_live_components.lua':
            registrations = re.search(r'^alert\([^\n]+', text, re.M).group()
            for kind in re.findall(r"alert\('([a-z]+)'\)", registrations):
                name = kind + '_alert'
                entry = (pascal(name), 1, True, {})
                namespaces['add'][name] = registered_components[name] = entry
    catalog = ['-- Generated by addons/luals/generate.py; do not edit.', 'return {']
    for scope, entries in namespaces.items():
        catalog.append('  ' + scope + ' = {')
        for name, (kind, option, component, _) in sorted(entries.items()):
            catalog.append(f"    {name} = {{type='Layercake.{kind}', option={option}, component={str(component).lower()}}},")
        catalog.append('  },')
    catalog.append('}\n')
    lines = ['---@meta', '-- Generated by addons/luals/generate.py; do not edit.', '']
    kinds = {}
    for entries in namespaces.values():
        for kind, _, component, methods in entries.values():
            kinds.setdefault((kind, component), {}).update(methods)
    for (kind, component), methods in sorted(kinds.items()):
        if component:
            bases = 'Layercake.Component<C, P>'
            if kind == 'TextEntrance':
                bases += ', Layercake.TextEntranceTiming'
            if kind == 'Keycap':
                bases = 'Layercake.Button<C, P>'
            if kind == 'SearchField':
                bases = 'Layercake.TextField<C, P>'
            if kind == 'QrCode':
                bases += ', Layercake.QrCodeResult'
            lines.append(f'---@class Layercake.{kind}<C, P>: {bases}')
            if kind in COMPONENT_PART_TYPES:
                lines.append(f'---@field parts {COMPONENT_PART_TYPES[kind]}')
            if kind in COMPONENT_LAYOUT_TYPES:
                lines.append(f'---@field layout {COMPONENT_LAYOUT_TYPES[kind]}')
            state_type = COMPONENT_STATE_TYPES.get(kind)
            if kind in SHARED_STATE_COMPONENTS and 'set_state' not in methods:
                state_type = state_type or COMPONENT_OPTION_TYPES.get(kind, f'Layercake.{kind}Options')
            if state_type:
                lines.append(f'---@field set_state fun(self: Layercake.{kind}, patch: {state_type}): self')
            methods = {**COMPONENT_INHERITED_METHODS.get(kind, {}), **methods}
            for method, arguments in sorted(methods.items()):
                if state_type and method == 'set_state':
                    continue
                parameters = {arg.strip() for arg in arguments.split(',')}
                signature = component_method(kind, method, parameters, declared)
                lines.append(f'---@field {method} {signature}')
        else:
            base = 'Layercake.SpatialNode<C>' if kind in ('Scene3D','Group3D','Sequence3D','Mesh','Model','Camera','Light') else 'Layercake.Node<C>'
            lines.append(f'---@class Layercake.{kind}<C>: {base}')
            tag = {'Code': 'Group', 'Sequence': 'Group', 'Sequence3D': 'Group3D', 'Camera': 'Camera3D',
                   'Mesh': 'Mesh3D', 'Model': 'Model3D', 'Light': 'Light3D'}.get(kind, kind)
            lines.append(f"---@field type '{tag}'")
            if kind == 'Shader':
                lines.append('---@field set_params fun(self: Layercake.Shader, params: Layercake.ShaderParams): self')
            if kind == 'Code':
                lines.append('---@field lines Layercake.Group<Layercake.Children>[]')
                lines.append('---@field set fun(self: Layercake.Code, properties: Layercake.CodeOptions): self')
            if kind in ('Scene3D', 'Group3D', 'Sequence3D', 'Mesh', 'Model', 'Camera', 'Light'):
                option = {'Model': 'ModelPatch', 'Sequence3D': 'Group3DOptions'}.get(kind, kind + 'Options')
                lines.append(f'---@field set fun(self: Layercake.{kind}, properties: Layercake.{option}): self')
            if kind == 'Sequence':
                lines.append('---@field sfx Layercake.SceneSfx Built-in SFX declared during setup, using sequence-local seconds.')
        lines.append('')
    for scope, entries in namespaces.items():
        factory = 'Add' if scope == 'add' else pascal(scope) + 'Add'
        lines.append(f'---@class Layercake.{factory}')
        if scope == 'add':
            for child in ('three_d', 'charts', 'diagrams', 'math'):
                lines.append(f'---@field {child} Layercake.{"ViewportAdd" if child == "three_d" else pascal(child) + "Add"}')
        if scope == 'add':
            lines.append('---@field component fun(self: Layercake.Add, options: table): Layercake.Node<Layercake.Children>')
        lines.append(f'---@field names fun(self: Layercake.{factory}): string[]')
        if scope != 'three_d':
            lines.append(f'---@field with_theme fun(self: Layercake.{factory}, overrides: Layercake.ThemeOptions): Layercake.{factory}')
        for name, (kind, option, component, _) in sorted(entries.items()):
            signature = constructor_signature(name, kind, option, component, factory,
                                              name if scope == 'three_d' else None)
            lines.append(f'---@field {name} {signature}')
        lines.append('')
    lines.append('---@class Layercake.ComponentBuilders')
    for name, (kind, option, component, _) in sorted(registered_components.items()):
        signature = constructor_signature(name, kind, option, component)
        lines.append(f'---@field {name} {signature}')
    lines += [
        '---@field pretty_json fun(value: table|string): string', '',
        '---@class Layercake.ThemedComponents: Layercake.ComponentBuilders',
        '---@field theme Layercake.ThemeOptions', '',
        '---@class Layercake.Components: Layercake.ComponentBuilders',
        '---@field names fun(): string[]',
        '---@field with_theme fun(overrides?: Layercake.ThemeOptions): Layercake.ThemedComponents',
        '',
    ]
    # Spatial root factory has no 2D constructors. The static factory includes
    # all spatial definitions; attachment validates their enclosing viewport.
    lines += ['---@class Layercake.Definitions: Layercake.Add',
              '---@field three_d Layercake.ThreeDAdd',
              '---@field with_theme fun(self: Layercake.Definitions, overrides: Layercake.ThemeOptions): Layercake.Definitions', '',
              '---@class Layercake.ViewportAdd',
              '---@field scene fun(self: Layercake.ViewportAdd, options?: Layercake.Scene3DOptions): Layercake.Scene3D<Layercake.Children>',
              '---@field names fun(self: Layercake.ViewportAdd): string[]', '',
              '---@class Layercake.SpatialChildrenAdd']
    for name, (kind, option, component, _) in sorted(namespaces['three_d'].items()):
        if name != 'scene':
            signature = constructor_signature(name, kind, option, component, 'SpatialChildrenAdd', name)
            lines.append(f'---@field {name} {signature}')
    lines += ['---@field names fun(self: Layercake.SpatialChildrenAdd): string[]', '',
              '---@class Layercake.SpatialAdd', '---@field three_d Layercake.SpatialChildrenAdd',
              '---@field names fun(self: Layercake.SpatialAdd): string[]', '']
    lines.append('---@class Layercake.NodeConstructors')
    node_constructors = dict(namespaces['add'])
    spatial_aliases = {}
    for name, entry in namespaces['three_d'].items():
        if name != 'sequence':
            alias = {'scene': 'scene3d', 'group': 'group3d'}.get(name, name)
            node_constructors[alias] = entry
            spatial_aliases[alias] = name
    for name, (kind, option, component, _) in sorted(node_constructors.items()):
        if component and name not in native and name not in node_methods:
            continue
        signature = constructor_signature(name, kind, option, component, 'Node', spatial_aliases.get(name))
        lines.append(f'---@field {name} {signature}')
    lines.append('')
    transitions = generate_transition_annotations((ROOT / 'src/lua/modules/transitions.lua').read_text())
    filters = generate_effect_annotations((ROOT / 'src/lua/modules/scene.lua').read_text())
    generated = {'layercake_catalog.lua': '\n'.join(catalog), 'library/constructors.lua': '\n'.join(lines),
                 'library/transitions.lua': '\n'.join(transitions), 'library/native_filters.lua': '\n'.join(filters)}
    validate_types(generated)
    return generated


def validate_types(generated):
    """Keep generated constructor signatures linked to real option and handle types."""
    library = dict(generated)
    for path in (OUT / 'library').glob('*.lua'):
        key = path.relative_to(OUT).as_posix()
        if key not in library:
            library[key] = path.read_text()
    definitions = {}
    for key, source in library.items():
        for name in re.findall(r'^---@(?:class|alias)\s+(?:\([^)]*\)\s+)?(Layercake\.\w+)', source, re.M):
            if name in definitions:
                raise ValueError(f'{name} is declared in both {definitions[name]} and {key}')
            definitions[name] = key
    for key, source in library.items():
        annotations = (line for line in source.splitlines() if line.startswith('---@'))
        references = set(re.findall(r'\bLayercake\.[A-Z]\w*', '\n'.join(annotations)))
        missing = references - definitions.keys()
        if missing:
            raise ValueError(f'{key} references undeclared types: {", ".join(sorted(missing))}')


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    for name, text in generate().items():
        path = OUT / name
        if args.check:
            if not path.exists() or path.read_text() != text:
                raise SystemExit('Regenerate ' + str(path) + ' with addons/luals/generate.py')
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(text)


if __name__ == '__main__':
    main()
