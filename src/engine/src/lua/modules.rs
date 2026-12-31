//! These are Lua source modules. Chunk names stay stable for diagnostics and
//! require() uses the same names in installed and development binaries.
use std::ffi::CStr;
pub(super) struct Module {
    pub name: &'static CStr,
    pub chunk: &'static CStr,
    pub source: &'static [u8],
}
macro_rules! preload {
    ($file:literal, $name:literal, $chunk:literal) => {
        Module {
            name: $name,
            chunk: $chunk,
            source: include_bytes!(concat!("../../../lua/modules/", $file, ".lua")),
        }
    };
}

#[rustfmt::skip]
pub(super) const PRELOAD:&[Module]=&[
    preload!("incremental", c"layercake.incremental", c"@layercake/incremental"),
    preload!("state", c"layercake.state", c"@layercake/state"),
    preload!("node_constructors", c"layercake.node_constructors", c"@layercake/node-constructors"),
    preload!("text_selectors", c"layercake.text_selectors", c"@layercake/text-selectors"),
    preload!("motion_styles", c"layercake.motion", c"@layercake/motion"),
    preload!("presentation", c"layercake.presentation", c"@layercake/presentation"),
    preload!("construction", c"layercake.construction", c"@layercake/construction"),
    preload!("particles", c"layercake.particles", c"@layercake/particles"),
    preload!("extended_components", c"layercake.extended_components", c"@layercake/extended-components"),
    preload!("advanced_components", c"layercake.advanced_components", c"@layercake/advanced-components"),
    preload!("timed_components", c"layercake.timed_components", c"@layercake/timed-components"),
    preload!("hierarchy_components", c"layercake.hierarchy_components", c"@layercake/hierarchy-components"),
    preload!("diagram_helpers", c"layercake.diagram_helpers", c"layercake.diagram_helpers"),
    preload!("mind_map_components", c"layercake.mind_map_components", c"layercake.mind_map_components"),
    preload!("tournament_bracket_components", c"layercake.tournament_bracket_components", c"layercake.tournament_bracket_components"),
    preload!("database_schema_components", c"layercake.database_schema_components", c"layercake.database_schema_components"),
    preload!("dependency_graph_components", c"layercake.dependency_graph_components", c"layercake.dependency_graph_components"),
    preload!("decision_tree_components", c"layercake.decision_tree_components", c"layercake.decision_tree_components"),
    preload!("fishbone_components", c"layercake.fishbone_components", c"layercake.fishbone_components"),
    preload!("comparison_components", c"layercake.comparison_components", c"layercake.comparison_components"),
    preload!("instrument_components", c"layercake.instrument_components", c"layercake.instrument_components"),
    preload!("presentation_components", c"layercake.presentation_components", c"layercake.presentation_components"),
    preload!("computing_components", c"layercake.computing_components", c"layercake.computing_components"),
    preload!("typography_components", c"layercake.typography_components", c"layercake.typography_components"),
    preload!("scrolling_components", c"layercake.scrolling_components", c"layercake.scrolling_components"),
    preload!("mechanical_components", c"layercake.mechanical_components", c"layercake.mechanical_components"),
    preload!("broadcast_components", c"layercake.broadcast_components", c"layercake.broadcast_components"),
    preload!("stage_components", c"layercake.stage_components", c"layercake.stage_components"),
    preload!("infographic_components", c"layercake.infographic_components", c"layercake.infographic_components"),
    preload!("design_controls_components", c"layercake.design_controls_components", c"layercake.design_controls_components"),
    preload!("kinetic_text_components", c"layercake.kinetic_text_components", c"layercake.kinetic_text_components"),
    preload!("radar_text_components", c"layercake.radar_text_components", c"layercake.radar_text_components"),
    preload!("orbit_rings_components", c"layercake.orbit_rings_components", c"layercake.orbit_rings_components"),
    preload!("glint_text_components", c"layercake.glint_text_components", c"layercake.glint_text_components"),
    preload!("mirror_title_components", c"layercake.mirror_title_components", c"layercake.mirror_title_components"),
    preload!("outline_tunnel_components", c"layercake.outline_tunnel_components", c"layercake.outline_tunnel_components"),
    preload!("lyric_components", c"layercake.lyric_components", c"layercake.lyric_components"),
    preload!("editorial_type_components", c"layercake.editorial_type_components", c"layercake.editorial_type_components"),
    preload!("rhythm_type_components", c"layercake.rhythm_type_components", c"layercake.rhythm_type_components"),
    preload!("night_type_components", c"layercake.night_type_components", c"layercake.night_type_components"),
    preload!("night_optics_components", c"layercake.night_optics_components", c"layercake.night_optics_components"),
    preload!("driving_components", c"layercake.driving_components", c"layercake.driving_components"),
    preload!("dashboard_components", c"layercake.dashboard_components", c"layercake.dashboard_components"),
    preload!("trace_title_components", c"layercake.trace_title_components", c"layercake.trace_title_components"),
    preload!("type_shuttle_components", c"layercake.type_shuttle_components", c"layercake.type_shuttle_components"),
    preload!("statistical_components", c"layercake.statistical_components", c"layercake.statistical_components"),
    preload!("physical_components", c"layercake.physical_components", c"layercake.physical_components"),
    preload!("paper_props_components", c"layercake.paper_props_components", c"layercake.paper_props_components"),
    preload!("motion_toolkit_helpers", c"layercake.motion_toolkit_helpers", c"layercake.motion_toolkit_helpers"),
    preload!("object_helpers", c"layercake.object_helpers", c"layercake.object_helpers"),
    preload!("kitchen_objects_components", c"layercake.kitchen_objects", c"layercake.kitchen_objects"),
    preload!("studio_objects_components", c"layercake.studio_objects", c"layercake.studio_objects"),
    preload!("science_objects_components", c"layercake.science_objects", c"layercake.science_objects"),
    preload!("kinetic_objects_components", c"layercake.kinetic_objects", c"layercake.kinetic_objects"),
    preload!("device_objects_components", c"layercake.device_objects", c"layercake.device_objects"),
    preload!("ui_helpers", c"layercake.ui_helpers", c"layercake.ui_helpers"),
    preload!("desktop_ui_components", c"layercake.desktop_ui", c"layercake.desktop_ui"),
    preload!("list_ui_components", c"layercake.list_ui", c"layercake.list_ui"),
    preload!("workspace_ui_components", c"layercake.workspace_ui", c"layercake.workspace_ui"),
    preload!("productivity_ui_components", c"layercake.productivity_ui", c"layercake.productivity_ui"),
    preload!("editor_ui_components", c"layercake.editor_ui", c"layercake.editor_ui"),
    preload!("motion_props_helpers", c"layercake.motion_props_helpers", c"layercake.motion_props_helpers"),
    preload!("interaction_props_components", c"layercake.interaction_props_components", c"layercake.interaction_props_components"),
    preload!("reveal_props_components", c"layercake.reveal_props_components", c"layercake.reveal_props_components"),
    preload!("tabletop_props_components", c"layercake.tabletop_props_components", c"layercake.tabletop_props_components"),
    preload!("simulation_props_components", c"layercake.simulation_props_components", c"layercake.simulation_props_components"),
    preload!("play_object_components", c"layercake.play_object_components", c"layercake.play_object_components"),
    preload!("signal_object_components", c"layercake.signal_object_components", c"layercake.signal_object_components"),
    preload!("workshop_mechanical_components", c"layercake.workshop_mechanical_components", c"layercake.workshop_mechanical_components"),
    preload!("workshop_flow_components", c"layercake.workshop_flow_components", c"layercake.workshop_flow_components"),
    preload!("workshop_fuse_components", c"layercake.workshop_fuse_components", c"layercake.workshop_fuse_components"),
    preload!("animated_props_helpers", c"layercake.animated_props_helpers", c"layercake.animated_props_helpers"),
    preload!("animated_play_components", c"layercake.animated_play_components", c"layercake.animated_play_components"),
    preload!("instrument_props_components", c"layercake.instrument_props_components", c"layercake.instrument_props_components"),
    preload!("commerce_components", c"layercake.commerce_components", c"layercake.commerce_components"),
    preload!("communication_components", c"layercake.communication_components", c"layercake.communication_components"),
    preload!("toolkit_chart_components", c"layercake.toolkit_chart_components", c"layercake.toolkit_chart_components"),
    preload!("animation_tool_components", c"layercake.animation_tool_components", c"layercake.animation_tool_components"),
    preload!("graphic_element_components", c"layercake.graphic_element_components", c"layercake.graphic_element_components"),
    preload!("social_components", c"layercake.social_components", c"layercake.social_components"),
    preload!("story_interaction_components", c"layercake.story_interaction_components", c"layercake.story_interaction_components"),
    preload!("social_format_components", c"layercake.social_format_components", c"layercake.social_format_components"),
    preload!("social_discovery_components", c"layercake.social_discovery_components", c"layercake.social_discovery_components"),
    preload!("creator_live_components", c"layercake.creator_live_components", c"layercake.creator_live_components"),
    preload!("social_insight_components", c"layercake.social_insight_components", c"layercake.social_insight_components"),
    preload!("youtube_controls_components", c"layercake.youtube_controls_components", c"layercake.youtube_controls_components"),
    preload!("youtube_action_bar_components", c"layercake.youtube_action_bar_components", c"layercake.youtube_action_bar_components"),
    preload!("analytical_components", c"layercake.analytical_components", c"@layercake/analytical-components"),
    preload!("explainer_components", c"layercake.explainer_components", c"@layercake/explainer-components"),
    preload!("teaching_components", c"layercake.teaching_components", c"@layercake/teaching-components"),
    preload!("symbol_components", c"layercake.symbol_components", c"@layercake/symbol-components"),
    preload!("data_components", c"layercake.data_components", c"@layercake/data-components"),
];
pub(super) const SCENE: (&CStr, &[u8]) = (
    c"@layercake",
    include_bytes!("../../../lua/modules/scene.lua"),
);
pub(super) const AUDIO: (&CStr, &[u8]) = (
    c"@layercake/audio",
    include_bytes!("../../../lua/modules/audio.lua"),
);
pub(super) const TRANSITIONS: (&CStr, &[u8]) = (
    c"@layercake/transitions",
    include_bytes!("../../../lua/modules/transitions.lua"),
);
pub(super) const COMPONENTS: (&CStr, &[u8]) = (
    c"@layercake/components",
    include_bytes!("../../../lua/modules/components.lua"),
);
pub(super) const TEXT_ENTRANCES: (&CStr, &[u8]) = (
    c"@layercake/text-entrances",
    include_bytes!("../../../lua/modules/text_entrances.lua"),
);

#[rustfmt::skip]
pub(super) const CATEGORIES:&[(&CStr,&[&CStr])]=&[
    (c"math", &[
        c"clamp", c"lerp", c"map_range", c"mix", c"noise",
        c"random", c"_gaussian_kde",
    ]),
    (c"animation", &[
        c"_sample_motion", c"cubic_bezier", c"between", c"crossfade", c"ease",
        c"easing", c"entrance", c"exit", c"fade", c"follow",
        c"frames", c"interpolate", c"oscillate", c"ping_pong", c"progress",
        c"pulse", c"repeat_progress", c"seconds", c"shake", c"slide",
        c"spring", c"stagger", c"timeline", c"tween", c"wipe",
    ]),
    (c"text", &[
        c"code_languages", c"code_themes", c"counter", c"cursor_blink", c"fit_text",
        c"format_number", c"highlight_code", c"latex", c"_math_color", c"measure_text",
        c"measure_rich_text", c"shapes", c"text_reveal", c"typewriter",
    ]),
    (c"geometry", &[
        c"_hand_drawn", c"_path_label_gap", c"_path_rect_gaps", c"connector", c"diagram_shape",
        c"polyline", c"morph",
    ]),
    (c"layout", &[
        c"anchor", c"fit",
    ]),
    (c"particles", &[
        c"particle_emitter", c"_smoke_gradient", c"_sample_preset",
    ]),
    (c"utils", &[
        c"slice", c"truthy",
    ]),
];
