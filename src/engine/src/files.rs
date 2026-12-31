//! Commit only complete outputs. Temporary files are siblings of their final
//! names so a failed write or decode leaves any previous output intact.
use sha2::{Digest, Sha256};
use std::{
    fs,
    io::{Read, Write},
    path::Path,
};
pub(crate) fn hash_file(path: &Path, mut digest: Sha256) -> Result<String, String> {
    let mut f = fs::File::open(path).map_err(|e| format!("Cannot read {}: {e}", path.display()))?;
    let mut buf = [0; 65536];
    loop {
        let n = f
            .read(&mut buf)
            .map_err(|e| format!("Cannot hash {}: {e}", path.display()))?;
        if n == 0 {
            break;
        }
        digest.update(&buf[..n]);
    }
    Ok(format!("{:x}", digest.finalize()))
}
pub(crate) fn temp(path: &Path) -> Result<tempfile::NamedTempFile, String> {
    let dir = path
        .parent()
        .filter(|dir| !dir.as_os_str().is_empty())
        .unwrap_or(Path::new("."));
    fs::create_dir_all(dir).map_err(|e| format!("Cannot create {}: {e}", dir.display()))?;
    tempfile::Builder::new()
        .prefix(".layercake-")
        .tempfile_in(dir)
        .map_err(|e| format!("Cannot create {}: {e}", path.display()))
}
pub(crate) fn save(path: &Path, bytes: &[u8]) -> Result<(), String> {
    let mut file = temp(path)?;
    file.write_all(bytes)
        .map_err(|e| format!("Cannot write {}: {e}", path.display()))?;
    file.persist(path)
        .map_err(|e| format!("Cannot save {}: {e}", path.display()))?;
    Ok(())
}
