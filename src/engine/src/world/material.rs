use super::*;

/// Store panoramas as RGBE and ordinary textures as straight 8-bit RGBA.
/// Image addresses are relative to the texture table for the current draw.
pub(super) struct Image {
    pub width: u32,
    pub height: u32,
    pub hdr: bool,
    pub pixels: Vec<u32>,
}
impl Image {
    pub fn rgba(image: &image::RgbaImage) -> Result<Rc<Self>> {
        let (width, height) = image.dimensions();
        Raster::validate(width, height)?;
        let pixels = image.pixels().map(|v| u32::from_le_bytes(v.0)).collect();
        Ok(Rc::new(Self {
            width,
            height,
            hdr: false,
            pixels,
        }))
    }
    fn hdr(path: &Path) -> Result<Rc<Self>> {
        let input = image::ImageReader::open(path)
            .map_err(|e| e.to_string())?
            .decode()
            .map_err(|e| e.to_string())?
            .into_rgb32f();
        let (width, height) = input.dimensions();
        Raster::validate(width, height)?;
        let pixels = input
            .pixels()
            .map(|p| {
                let [r, g, b] = p.0;
                let peak = r.max(g).max(b);
                if peak < 1e-30 {
                    return 0;
                }
                let e = (peak.log2().floor() + 1.).clamp(-120., 127.);
                let convert = |v: f32| (v * 2f32.powf(8. - e)) as u8;
                u32::from_le_bytes([convert(r), convert(g), convert(b), (e + 128.) as u8])
            })
            .collect();
        Ok(Rc::new(Self {
            width,
            height,
            hdr: true,
            pixels,
        }))
    }
}
#[derive(Clone)]
pub(super) struct Material {
    pub color: Vec4,
    pub emissive: Vec3,
    pub metal: f32,
    pub rough: f32,
    pub specular: f32,
    pub unlit: bool,
    pub double: bool,
    pub texture: Option<Rc<Image>>,
    pub normal_map: Option<Rc<Image>>,
    pub metal_map: Option<Rc<Image>>,
    pub rough_map: Option<Rc<Image>>,
    pub packed: bool,
    pub cutoff: f32,
    pub offset: Vec2,
    pub scale: Vec2,
    pub angle: f32,
}
impl Default for Material {
    fn default() -> Self {
        Self {
            color: Vec4::ONE,
            emissive: Vec3::ZERO,
            metal: 0.,
            rough: 0.5,
            specular: 1.,
            unlit: false,
            double: false,
            texture: None,
            normal_map: None,
            metal_map: None,
            rough_map: None,
            packed: false,
            cutoff: 0.,
            offset: Vec2::ZERO,
            scale: Vec2::ONE,
            angle: 0.,
        }
    }
}
impl Image {
    pub(super) fn load(path: &Path) -> Result<Rc<Self>> {
        if !path.is_file() {
            return Err(format!("3D resource not found: {}", path.display()));
        }
        let hdr = path
            .extension()
            .is_some_and(|ext| ext.eq_ignore_ascii_case("hdr"));
        let image = if hdr {
            Image::hdr(path)?
        } else {
            Image::rgba(&crate::media::assets::load_image(path, None)?)?
        };
        Ok(image)
    }
}
impl Cache {
    pub(super) fn texture(&mut self, root: &Path, value: &Json) -> Result<Option<Rc<Image>>> {
        if value.is_null() || value == "" {
            return Ok(None);
        }
        let name = value
            .as_str()
            .ok_or("Texture must name a local image file")?;
        self.file(&root.join(name)).map(Some)
    }
    pub(super) fn material(&mut self, root: &Path, p: &Json) -> Result<Material> {
        if !p.is_null() && !p.is_object() {
            return Err("Material must be a table".into());
        }
        let mut color = linear(color_value(p, "color", "#cccccc")?);
        color.w *= limited(p, "opacity", 1., 0., 1.)?;
        Ok(Material {
            color,
            emissive: triple(p, "emissive", Vec3::ZERO)?,
            metal: limited(p, "metalness", 0., 0., 1.)?,
            rough: limited(p, "roughness", 0.5, 0., 1.)?,
            unlit: switch(p, "unlit", false)?,
            double: switch(p, "double-sided", false)?,
            texture: self.texture(root, &p["texture"])?,
            normal_map: self.texture(root, get(p, "normal-map"))?,
            metal_map: self.texture(root, get(p, "metalness-map"))?,
            rough_map: self.texture(root, get(p, "roughness-map"))?,
            ..Default::default()
        })
    }
}
