//! One byte budget covers imported and generated geometry, animation data
//! and texture pixels. Live draws hold their own references, so eviction
//! never invalidates an in-progress frame.
use super::*;
use crate::cache::{Lru, Version};
use std::cell::RefCell;

const BUDGET: usize = 512 << 20;
type Dependencies = HashMap<PathBuf, Option<Version>>;

#[derive(Clone, Eq, Hash, PartialEq)]
enum Key {
    Primitive(String),
    Texture(PathBuf),
    Model(PathBuf),
}
enum Resource {
    Primitive(Rc<Mesh>),
    Texture(Rc<Image>),
    Model(Rc<model::Model>, Dependencies),
}
pub(crate) struct Cache {
    assets: Lru<Key, Resource>,
    // The OBJ reader accepts a shared callback. Record external buffers,
    // material libraries and textures only for the lifetime of one import.
    loading: Option<RefCell<Dependencies>>,
}

pub(super) fn storage<T>(items: &Vec<T>) -> usize {
    items.capacity() * size_of::<T>()
}
impl Mesh {
    pub(super) fn byte_cost(&self) -> usize {
        size_of::<Self>() + storage(&self.nodes) + storage(&self.triangles)
    }
}
impl Image {
    pub(super) fn byte_cost(&self) -> usize {
        size_of::<Self>() + storage(&self.pixels)
    }
}

impl Default for Cache {
    fn default() -> Self {
        Self {
            assets: Lru::new(BUDGET),
            loading: None,
        }
    }
}
impl Cache {
    pub(crate) fn retained(&self) -> usize {
        self.assets.retained()
    }

    pub(super) fn dependency(&self, path: &Path) -> Option<Version> {
        let version = Version::read(path);
        if let Some(loading) = &self.loading {
            loading.borrow_mut().insert(path.to_owned(), version);
        }
        version
    }

    pub(super) fn primitive(&mut self, name: &str) -> Result<Rc<Mesh>> {
        let key = Key::Primitive(name.to_owned());
        let version = Version::default();
        if let Some(Resource::Primitive(mesh)) = self.assets.get(&key, version, true) {
            return Ok(mesh.clone());
        }
        let mesh = mesh::primitive(name)?;
        self.assets.insert(
            key,
            version,
            Resource::Primitive(mesh.clone()),
            mesh.byte_cost(),
        );
        Ok(mesh)
    }

    pub(super) fn file(&mut self, path: &Path) -> Result<Rc<Image>> {
        let key = Key::Texture(path.into());
        let stamp = self.dependency(path);
        if let Some(Resource::Texture(image)) =
            self.assets
                .get(&key, stamp.unwrap_or_default(), stamp.is_some())
        {
            return Ok(image.clone());
        }
        let image = Image::load(path)?;
        if let Some(version) = stamp {
            self.assets.insert(
                key,
                version,
                Resource::Texture(image.clone()),
                image.byte_cost(),
            );
        }
        Ok(image)
    }

    pub(super) fn model(&mut self, path: &Path) -> Result<Rc<model::Model>> {
        let key = Key::Model(path.into());
        let stamp = Version::read(path);
        if let Some(Resource::Model(model, files)) =
            self.assets
                .get(&key, stamp.unwrap_or_default(), stamp.is_some())
        {
            if files
                .iter()
                .all(|(path, stamp)| Version::read(path) == *stamp)
            {
                return Ok(model.clone());
            }
            self.assets.remove(&key);
        }
        self.loading = Some(RefCell::default());
        let result = model::Model::load(self, path);
        let files = self.loading.take().unwrap().into_inner();
        let model = Rc::new(
            result.map_err(|e| format!("Model import failed for {}: {e}", path.display()))?,
        );
        if let Some(version) = stamp
            && files.values().all(Option::is_some)
        {
            let file_bytes = files.capacity() * size_of::<(PathBuf, Option<Version>)>()
                + files.keys().map(|p| p.capacity()).sum::<usize>();
            let cost = model.byte_cost() + file_bytes;
            self.assets
                .insert(key, version, Resource::Model(model.clone(), files), cost);
        }
        Ok(model)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::fs;

    #[test]
    fn cost_not_model_count_controls_eviction() -> Result<()> {
        let tmp = tempfile::tempdir().unwrap();
        let a = tmp.path().join("a.obj");
        let b = tmp.path().join("b.obj");
        let c = tmp.path().join("c.obj");
        for path in [&a, &b, &c] {
            fs::write(path, "v 0 0 0\nv 2 0 0\nv 0 1 0\nf 1 2 3\n").unwrap();
        }
        let mut cache = Cache::default();
        let a1 = cache.model(&a)?;
        let bytes = cache.retained();
        assert!(bytes > size_of::<model::Model>());
        cache.assets.resize(bytes * 2);
        let b1 = cache.model(&b)?;
        assert!(Rc::ptr_eq(&a1, &cache.model(&a)?));
        let _ = cache.model(&c)?;
        assert_eq!(cache.retained(), bytes * 2);
        assert!(Rc::ptr_eq(&a1, &cache.model(&a)?));
        assert!(!Rc::ptr_eq(&b1, &cache.model(&b)?));
        // Oversized objects can be drawn but must not become resident.
        cache.assets.resize(bytes - 1);
        assert!(!Rc::ptr_eq(&cache.model(&a)?, &cache.model(&a)?));
        assert_eq!(cache.retained(), 0);
        Ok(())
    }

    #[test]
    fn edits_to_external_materials_and_textures_invalidate_the_model() -> Result<()> {
        let tmp = tempfile::tempdir().unwrap();
        let obj = tmp.path().join("textured.obj");
        let mtl = tmp.path().join("colors.mtl");
        let png = tmp.path().join("colors.png");
        fs::write(
            &obj,
            "mtllib colors.mtl\nv 0 0 0\nv 2 0 0\nv 0 1 0\nusemtl surface\nf 1 2 3\n",
        )
        .unwrap();
        fs::write(&mtl, "newmtl surface\nKd 1 0 0\n").unwrap();
        let mut cache = Cache::default();
        let flat = cache.model(&obj)?;
        assert!(Rc::ptr_eq(&flat, &cache.model(&obj)?));
        image::RgbaImage::new(10, 12).save(&png).unwrap();
        fs::write(&mtl, "newmtl surface\nmap_Kd colors.png\n").unwrap();
        let textured = cache.model(&obj)?;
        assert!(!Rc::ptr_eq(&flat, &textured));
        assert!(cache.retained() >= flat.byte_cost() + 10 * 12 * 4);
        assert!(Rc::ptr_eq(&textured, &cache.model(&obj)?));
        fs::remove_file(&png).unwrap();
        assert!(cache.model(&obj).is_err());
        image::RgbaImage::new(3, 5).save(&png).unwrap();
        assert!(!Rc::ptr_eq(&textured, &cache.model(&obj)?));
        Ok(())
    }
}
