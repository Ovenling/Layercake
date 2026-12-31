//! Immutable draw lists for both the interactive worker and offline export.
//! Local paint can outlive a parent transform. Subtree reuse additionally
//! requires the same inherited state, first-layout roles and paint order.
mod header;
mod invalidate;
mod paint;
mod snapshot;
mod walk;
use super::super::value::Key;
use super::{Graph, Handle, Id, Node, Primitive, Properties, Result, Revisions, Value, schema};
use crate::geometry::Rect;
use glam::{Affine2, Mat2, Vec2};
use header::Bounds;
use paint::Props;
pub(crate) use paint::{Mask, Operand, Paint, Shape, Transform};
use serde_json::{Value as Json, json};
use std::sync::Arc;

impl Transform {
    pub(crate) fn matrix(&self) -> Affine2 {
        let anchor = Vec2::new(self.anchor_x as f32, self.anchor_y as f32);
        let scale = Vec2::new(
            (self.scale * self.scale_x) as f32,
            (self.scale * self.scale_y) as f32,
        );
        let shear = Mat2::from_cols(
            Vec2::new(1., self.skew_y.to_radians().tan() as f32),
            Vec2::new(self.skew_x.to_radians().tan() as f32, 1.),
        );
        let rotation = match self.rotation.rem_euclid(360.) {
            0. => Mat2::IDENTITY,
            90. => Mat2::from_cols(Vec2::Y, Vec2::NEG_X),
            180. => Mat2::from_cols(Vec2::NEG_X, Vec2::NEG_Y),
            270. => Mat2::from_cols(Vec2::NEG_Y, Vec2::X),
            _ => Mat2::from_angle((self.rotation as f32).to_radians()),
        };
        let matrix = rotation * shear * Mat2::from_diagonal(scale);
        Affine2::from_mat2_translation(
            matrix,
            Vec2::new(self.x as f32, self.y as f32) + anchor - matrix * anchor,
        )
    }
}
#[derive(Debug, Clone)]
pub(crate) struct Clip {
    pub mask: Mask,
    pub matrix: Affine2,
}
pub(crate) type Layers = Vec<Arc<Layer>>;
#[derive(Debug, Clone)]
pub(crate) struct Layer {
    pub identity: (u64, u64),
    pub kind: Key,
    pub paint: Arc<Paint>,
    pub matrix: Affine2,
    pub opacity: f64,
    pub z: f64,
    pub blend: Key,
    pub masks: Arc<[Clip]>,
    pub effects: Arc<[Json]>,
    pub operands: Vec<Operand>,
    pub scene3d: Json,
    pub uniforms: Json,
    pub children: Layers,
}
impl std::ops::Deref for Layer {
    type Target = Paint;
    fn deref(&self) -> &Paint {
        &self.paint
    }
}

#[derive(Default, Clone, Copy, PartialEq)]
struct AssemblyKey {
    subtree: u64,
    ancestors: u64,
    loaded: u8,
    width: i32,
    height: i32,
}
#[derive(Clone)]
struct Assembly {
    key: AssemblyKey,
    loaded_after: u8,
    records: usize,
    list: Arc<[Arc<Layer>]>,
}
#[derive(Clone)]
struct Draw {
    revisions: Revisions,
    paint: Arc<Paint>,
    size: Option<Rect>,
}
#[derive(Clone, Default)]
pub(super) struct Entry {
    handle: Option<Handle>,
    assembly: Option<Assembly>,
    draw: Option<Draw>,
}
#[derive(Clone, Default)]
pub(super) struct Cache {
    pub(in crate::scene::graph) entries: Vec<Entry>,
    first: Option<header::FirstNodes>,
    bounds: Bounds,
}

#[derive(Default, Debug, Clone)]
pub(crate) struct Metrics {
    pub visited: usize,
    pub reused: usize,
    pub built: usize,
    pub shared: usize,
    pub layouts: usize,
    pub paints: usize,
    pub contexts: usize,
    pub transforms: usize,
    pub revision: u64,
}
impl Metrics {
    pub fn json(&self) -> Json {
        json!({"nodesVisited":self.visited,"retainedSubtreesReused":self.reused,"preparedDrawsBuilt":self.built,
            "preparedDrawsShared":self.shared,"textLayoutsPrepared":self.layouts,"paintPayloadsPrepared":self.paints,
            "drawContextsPrepared":self.contexts,
            "transformsResolved":self.transforms,"sceneRevision":self.revision})
    }
}

impl Graph {
    pub(in crate::scene) fn prepare(
        &mut self,
        width: i32,
        height: i32,
        uniforms: &schema::Uniforms,
    ) -> Result<(Layers, Metrics)> {
        if self.revision == 0 {
            self.validate_tree()?
        }
        let first = self.first_nodes()?;
        let bounds = self.scene_header(first)?;
        self.invalidate_layout(bounds);
        let mut storage = std::mem::take(&mut self.cache);
        let cache = Arc::make_mut(&mut storage);
        cache.first = Some(first);
        cache.bounds = bounds;
        cache.entries.resize_with(self.slots.len(), Entry::default);
        let mut metrics = Metrics {
            revision: self.revision,
            ..Default::default()
        };
        let result = walk::assemble(self, cache, width, height, uniforms, &mut metrics);
        self.cache = storage;
        result.map(|items| (items, metrics))
    }
}
