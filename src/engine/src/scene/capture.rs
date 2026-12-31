//! Stable compositing and track-matte dependencies for both renderers.
use super::Layers;
use std::collections::{HashMap, HashSet};

// Blend indices are part of the composition shader's uniform layout.
const MODES: [&str; 16] = [
    "normal",
    "multiply",
    "screen",
    "overlay",
    "darken",
    "lighten",
    "color-dodge",
    "color-burn",
    "hard-light",
    "soft-light",
    "difference",
    "exclusion",
    "add",
    "plus",
    "subtract",
    "scene-transition",
];

#[derive(Default)]
struct Item<'a> {
    name: &'a str,
    blend: &'a str,
    matte: &'a str,
    mode: &'a str,
    visible: bool,
    z: f64,
}

#[derive(Debug)]
pub(crate) struct Pass {
    pub through: usize,
    pub source: usize,
    pub matte: Option<usize>,
    pub blend: i32,
    pub matte_mode: i32,
    pub hidden: bool,
    pub release_source: bool,
    pub release_matte: bool,
}

pub(crate) fn passes(layers: &Layers) -> Vec<Pass> {
    let items: Vec<_> = layers
        .iter()
        .map(|p| Item {
            name: p.layer_id.string(),
            blend: &p.blend,
            matte: p.track_matte.string(),
            mode: p.matte_mode.string(),
            visible: p.matte_visible,
            z: p.z,
        })
        .collect();
    plan(&items)
}

fn plan(items: &[Item<'_>]) -> Vec<Pass> {
    let mut order: Vec<_> = (0..items.len()).collect();
    let z = |i: usize| if items[i].z.is_nan() { 0. } else { items[i].z };
    order.sort_by(|&a, &b| z(a).partial_cmp(&z(b)).unwrap());

    // All copies of a referenced name are matte sources. As in painting,
    // the last one in Z order supplies its pixels, even for a forward reference.
    let references: HashSet<_> = items
        .iter()
        .map(|p| p.matte)
        .filter(|m| !m.is_empty())
        .collect();
    let mut sources = HashMap::new();
    for &i in &order {
        if references.contains(items[i].name) {
            sources.insert(items[i].name, i);
        }
    }
    let mut passes = Vec::with_capacity(items.len());
    let mut through = 0;
    for source in order {
        let item = &items[source];
        let hidden = !item.visible && references.contains(item.name);
        let matte = if hidden {
            None
        } else {
            sources.get(item.matte).copied()
        };
        // Software temporal effects advance in authored order. Produce only
        // as many captures as the current Z-ordered operation needs.
        through = through.max(source.max(matte.unwrap_or(source)) + 1);
        passes.push(Pass {
            through,
            source,
            matte,
            hidden,
            blend: MODES
                .iter()
                .position(|&name| name == item.blend)
                .unwrap_or_default() as i32,
            matte_mode: i32::from(item.mode.starts_with("luma")) * 2
                + i32::from(item.mode.contains("invert")),
            release_source: false,
            release_matte: false,
        });
    }
    let mut used = vec![false; items.len()];
    for p in passes.iter_mut().rev() {
        p.release_source = !std::mem::replace(&mut used[p.source], true);
        p.release_matte = p
            .matte
            .is_some_and(|i| !std::mem::replace(&mut used[i], true));
    }
    passes
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn forward_mattes_retain_the_last_duplicate_through_its_final_use() {
        let p = plan(&[
            Item {
                matte: "星",
                mode: "luma-inverted",
                blend: "multiply",
                ..Item::default()
            },
            Item {
                name: "星",
                z: -1.,
                ..Item::default()
            },
            Item {
                name: "星",
                z: -2.,
                ..Item::default()
            },
            Item {
                matte: "星",
                ..Item::default()
            },
        ]);
        assert_eq!(p.iter().map(|p| p.source).collect::<Vec<_>>(), [2, 1, 0, 3]);
        assert!(p[0].hidden && p[1].hidden && !p[1].release_source);
        assert_eq!((p[2].matte, p[2].blend, p[2].matte_mode), (Some(1), 1, 3));
        assert!(!p[2].release_matte && p[3].release_matte);
    }
    #[test]
    fn missing_and_visible_self_references_are_released_once() {
        let p = plan(&[
            Item {
                matte: "later",
                ..Item::default()
            },
            Item {
                name: "mask",
                matte: "mask",
                visible: true,
                ..Item::default()
            },
            Item {
                matte: "missing",
                z: f64::NAN,
                ..Item::default()
            },
            Item {
                name: "later",
                ..Item::default()
            },
        ]);
        assert!(p.iter().all(|p| p.through == 4));
        assert_eq!(p[0].matte, Some(3));
        assert!(p[1].release_source && !p[1].release_matte && !p[1].hidden);
        assert_eq!(p[1].matte, Some(1));
        assert!(p[2].matte.is_none() && !p[2].hidden);
        assert!(p[3].hidden && p[3].release_source);
    }
}
