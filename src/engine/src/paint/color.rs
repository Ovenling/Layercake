//! Parse the composition format's #AARRGGBB colors as well as SVG names.
/// Return straight RGBA channels for a Layercake color, including alpha-first hex.
pub fn parse(s: &str) -> Option<[u8; 4]> {
    let s = s.trim();
    if let Some(hex) = s.strip_prefix('#') {
        if !hex.is_ascii() {
            return None;
        }
        let n = if hex.len() == 8 { 2 } else { hex.len() / 3 };
        if !matches!(hex.len(), 3 | 6 | 8 | 9 | 12) {
            return None;
        }
        let component = |i| {
            u32::from_str_radix(&hex[i..i + n], 16).ok().map(|v| {
                let range = (1u32 << (4 * n)) - 1;
                ((v * 255 + range / 2) / range) as u8
            })
        };
        let i = usize::from(hex.len() == 8) * 2;
        return Some([
            component(i)?,
            component(i + n)?,
            component(i + 2 * n)?,
            if i == 2 { component(0)? } else { 255 },
        ]);
    }
    if s.eq_ignore_ascii_case("transparent") {
        return Some([0; 4]);
    }
    let c = s.parse::<svgtypes::Color>().ok()?;
    Some([c.red, c.green, c.blue, c.alpha])
}
#[cfg(feature = "native")]
pub(crate) fn hex([r, g, b, a]: [u8; 4]) -> String {
    format!("#{a:02x}{r:02x}{g:02x}{b:02x}")
}
#[cfg(feature = "native")]
pub(crate) fn floats(c: [u8; 4]) -> [f32; 4] {
    c.map(|b| b as f32 / 255.)
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn alpha_precedes_rgb() {
        assert_eq!(parse("#55FF8800"), Some([255, 136, 0, 85]));
        assert_eq!(parse("#f08"), Some([255, 0, 136, 255]));
        assert_eq!(parse("#3ü3"), None);
        assert_eq!(parse("navy"), Some([0, 0, 128, 255]));
    }
}
