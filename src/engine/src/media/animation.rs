pub(super) fn animated_png(data: &[u8]) -> bool {
    let Some(mut chunks) = data.strip_prefix(b"\x89PNG\r\n\x1a\n") else {
        return false;
    };
    while chunks.len() >= 12 {
        let length = u32::from_be_bytes([chunks[0], chunks[1], chunks[2], chunks[3]]) as usize;
        if length > chunks.len() - 12 {
            return false;
        }
        match &chunks[4..8] {
            b"acTL" => return true,
            b"IDAT" => return false,
            _ => chunks = &chunks[length + 12..],
        }
    }
    false
}
pub(super) fn animation_frame(t: &[f64], seconds: f64) -> usize {
    t.partition_point(|&end| end <= seconds + 1e-9)
        .min(t.len().saturating_sub(1))
}
pub(super) fn lottie_frame(seconds: f64, fps: f64, frames: usize) -> usize {
    ((seconds * fps + 1e-8).floor() as usize).min(frames.saturating_sub(1))
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn chunk_order_and_truncation() {
        assert!(animated_png(b"\x89PNG\r\n\x1a\n\0\0\0\0acTL----"));
        assert!(!animated_png(
            b"\x89PNG\r\n\x1a\n\0\0\0\0IDAT----\0\0\0\0acTL----"
        ));
        assert!(!animated_png(b"\x89PNG\r\n\x1a\n\xff\xff\xff\xffacTL----"));
    }
    #[test]
    fn frame_at_boundaries() {
        let ends = [0.25, 0.5, 0.75];
        for (time, frame) in [(0., 0), (0.25, 1), (0.749, 2), (0.75, 2), (2., 2)] {
            assert_eq!(animation_frame(&ends, time), frame);
            assert_eq!(lottie_frame(time, 4., 3), frame);
        }
    }
}
