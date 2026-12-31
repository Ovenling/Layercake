//! Built-in filters are selected by exact resource name. User shaders
//! may have the same file name in a different directory.
use serde_json::Value;

// Join the resource path at compile time. Aliases use a hyphen in Lua.
macro_rules! filters {
    ($($name:literal),+ $(,)?)=>{
        pub(crate) fn shader(name:&str)->&'static str {
            let normalized;
            let name=if name.contains('-'){
                normalized=name.replace('-',"_");
                normalized.as_str()
            }else{name};
            match name {
                $($name=>concat!("layercake://shaders/",$name,".frag"),)+
                _=>""
            }
        }
        #[cfg(test)]
        const NAMES:&[&str]=&[$($name),+];
    }
}
filters! {
    "accordion",
    "anamorphic_flare",
    "aperture_tiles",
    "arc_weld",
    "ascii_mono",
    "ascii_mosaic",
    "basket_weave",
    "bevel_light",
    "binary_stream",
    "blueprint_scan",
    "braided_stream",
    "broken_mirror",
    "brushed_steel",
    "burning_fire",
    "byte_blocks",
    "candy_stripes",
    "carbon_fiber",
    "caustic_light",
    "chain_drive",
    "chain_mail",
    "chains",
    "chase_lights",
    "chromatic_breath",
    "chromatic_rings",
    "circuit_trace",
    "cmyk_press",
    "confetti_burst",
    "constellation",
    "contour_sonar",
    "cracked_glaze",
    "cross_stitch",
    "crosshatch",
    "crt_display",
    "cushion",
    "cut_crystal",
    "cyanotype",
    "cylindrical_wrap",
    "damage_flash",
    "dashed_outline",
    "data_packets",
    "diffraction_spikes",
    "dot_orbit",
    "dragon_embers",
    "echo_rotate",
    "echo_zoom",
    "edge_current",
    "embroidered_stitch",
    "engraving",
    "explosion",
    "fiber_optics",
    "fireworks",
    "flag_wave",
    "flip_discs",
    "fluted_glass",
    "focus_orbit",
    "focus_reveal",
    "foil_glide",
    "frayed_fabric",
    "frosted_glass",
    "glass_break",
    "glass_orb",
    "glass_tiles",
    "glitch_border",
    "glitter_burst",
    "glitter_coat",
    "glyph_rain",
    "god_rays",
    "growing_vines",
    "halation",
    "handheld",
    "heartbeat",
    "heat_haze",
    "herringbone",
    "hex_relief",
    "holographic_foil",
    "jelly",
    "kaleidoscope",
    "knife_cuts",
    "lacquer",
    "laser_raster",
    "lava_stream",
    "lcd_cells",
    "led_matrix",
    "lens_flash",
    "lenticular_tilt",
    "lightning",
    "line_wave",
    "linocut",
    "liquid_chrome",
    "liquid_warp",
    "logic_gates",
    "luggage_tags",
    "magnifying_glass",
    "marker_outline",
    "microchip",
    "money_flow",
    "mosaic_grout",
    "neon_tube",
    "neural_paths",
    "newsprint",
    "oil_slick",
    "op_checker",
    "page_curl",
    "paper_shred",
    "paper_tear",
    "parallax_relief",
    "pencil_wobble",
    "pin_art",
    "pinwheel_tiles",
    "pixel_scatter",
    "plotter_paths",
    "polar_twist",
    "polar_wrap",
    "police_tape",
    "prism_split",
    "radar_sweep",
    "radial_slats",
    "rain_lens",
    "recursive_zoom",
    "respawn_dither",
    "ripple_lens",
    "risograph_ink",
    "rosette_tiles",
    "sand_erosion",
    "scratchboard",
    "sequin_flip",
    "seven_segment",
    "shape_mosaic",
    "shockwave",
    "shoreline",
    "signal_blocks",
    "sketched_border",
    "sliding_tiles",
    "slit_stretch",
    "smoke",
    "sonogram",
    "spectral_echo",
    "speed_boost",
    "speed_lines",
    "spell_circle",
    "spherical_wrap",
    "stained_glass",
    "steam_veil",
    "sticker_peel",
    "stipple",
    "syntax_highlight",
    "tensor_planes",
    "terrazzo",
    "tile_reveal",
    "triangular_facets",
    "vhs_tracking",
    "vinyl_groove",
    "voxel_relief",
    "water_stream",
    "wave_ribbons",
    "wood_rings",
    "woven_fabric",
    "xray_scan",
    "zipper_rows",
}

#[derive(Default)]
pub(crate) struct Resources {
    pub alpha: bool,
    pub contour: bool,
    pub border: bool,
    pub money: bool,
    pub dashed: bool,
    pub particles: bool,
    pub gpu_only: bool,
}

pub(crate) fn resources(path: &str) -> Resources {
    let builtin = path
        .strip_prefix("layercake://shaders/")
        .and_then(|s| s.strip_suffix(".frag"))
        .unwrap_or("");
    let border = matches!(
        builtin,
        "frayed_fabric" | "arc_weld" | "chase_lights" | "chain_drive" | "sand_erosion"
    );
    let flag_wave = builtin == "flag_wave";
    let dashed = builtin == "dashed_outline";
    let money = builtin == "money_flow";
    Resources {
        alpha: path.ends_with("/chains.frag"),
        contour: border
            || money
            || dashed
            || matches!(builtin, "shoreline" | "contour_sonar" | "police_tape"),
        border,
        money,
        dashed,
        particles: matches!(builtin, "fireworks" | "confetti_burst"),
        gpu_only: !(flag_wave || dashed),
    }
}

pub(crate) struct Atlas {
    pub timing: [f32; 4],
    pub style: [f32; 4],
}

pub(crate) fn atlas(path: &str, uniforms: &Value, frame: f64, fps: f64) -> Atlas {
    let get = |key: &str, default: f32| {
        uniforms
            .get(key)
            .and_then(Value::as_f64)
            .map_or(default, |v| v as f32)
    };
    let clock = |speed| {
        [
            if fps > 0. { (frame / fps) as f32 } else { 0. },
            get("speed", speed),
            get("phase", 0.),
            get("time_offset", 0.),
        ]
    };
    let (pitch, size, mode) = match path.rsplit('/').next().unwrap_or_default() {
        "money_flow.frag" => {
            return Atlas {
                timing: clock(0.65),
                style: [get("bill_size", 26.), get("seed", 31.), 0., 0.],
            };
        }
        "arc_weld.frag" => (160., 10., 3.),
        "chase_lights.frag" => (
            get("spacing", 22.).clamp(10., 36.),
            2. * get("bulb_size", 5.).clamp(2., 7.),
            0.,
        ),
        "chain_drive.frag" => {
            let size = get("link_size", 20.).clamp(10., 32.);
            (size * 0.72, size, 2.)
        }
        "sand_erosion.frag" => {
            let size = 2. * get("grain", 1.5).clamp(0.75, 3.);
            ((size * 2.1).max(5.), size, 0.)
        }
        "frayed_fabric.frag" => (8. - 5. * get("density", 0.7).clamp(0., 1.), 6., 0.),
        _ => (20., 12., 0.),
    };
    // Static anchors can stay cached while their material clock advances.
    Atlas {
        timing: if mode == 0. { [0.; 4] } else { clock(0.5) },
        style: [pitch, get("seed", 0.).clamp(0., 65535.), mode, size],
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn builtins_and_aliases() {
        assert_eq!(NAMES.len(), 159);
        for name in NAMES {
            let resource = shader(name);
            let flags = resources(resource);
            assert_eq!(resource, shader(&name.replace('_', "-")));
            assert_eq!(
                flags.gpu_only,
                !matches!(*name, "flag_wave" | "dashed_outline")
            );
            assert_eq!(
                flags.particles,
                matches!(*name, "confetti_burst" | "fireworks")
            );
        }
        assert_eq!(shader("not-a-preset"), "");
        assert!(!resources("/custom/money_flow.frag").contour);
        assert!(resources(shader("arc-weld")).border);
    }
}
