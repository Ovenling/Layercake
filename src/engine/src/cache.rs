//! File-versioned least-recently-used caches. Decoders, decoded images and
//! 3D resources share eviction logic and maintain independent byte budgets.
use std::{
    collections::{BTreeMap, HashMap},
    hash::Hash,
    path::Path,
};

#[derive(Clone, Copy, PartialEq, Eq, Default)]
pub(super) struct Version {
    modified: i64,
    changed: i64,
    bytes: i64,
}
struct Record<V> {
    version: Version,
    value: V,
    used: u64,
    cost: usize,
}
pub(super) struct Lru<K, V> {
    budget: usize,
    retained: usize,
    clock: u64,
    entries: HashMap<K, Record<V>>,
    order: BTreeMap<u64, K>,
}
impl<K: Eq + Hash + Clone, V> Lru<K, V> {
    pub(super) fn new(budget: usize) -> Self {
        Self {
            budget,
            retained: 0,
            clock: 0,
            entries: HashMap::new(),
            order: BTreeMap::new(),
        }
    }
    pub(super) fn retained(&self) -> usize {
        self.retained
    }
    pub(super) fn resize(&mut self, budget: usize) {
        self.budget = budget;
        while self.retained > self.budget {
            let Some((_, key)) = self.order.pop_first() else {
                break;
            };
            if let Some(entry) = self.entries.remove(&key) {
                self.retained -= entry.cost;
            }
        }
    }
    pub(super) fn remove(&mut self, key: &K) {
        if let Some(entry) = self.entries.remove(key) {
            self.order.remove(&entry.used);
            self.retained -= entry.cost;
        }
    }
    pub(super) fn insert(&mut self, key: K, version: Version, value: V, cost: usize) {
        self.remove(&key);
        if cost > self.budget {
            return;
        }
        self.clock += 1;
        self.order.insert(self.clock, key.clone());
        self.retained += cost;
        self.entries.insert(
            key,
            Record {
                version,
                value,
                used: self.clock,
                cost,
            },
        );
        self.resize(self.budget);
    }
    pub(super) fn get(&mut self, key: &K, version: Version, enabled: bool) -> Option<&V> {
        self.get_mut(key, version, enabled).map(|v| &*v)
    }
    pub(super) fn get_mut(&mut self, key: &K, version: Version, enabled: bool) -> Option<&mut V> {
        let r = self.entries.get(key)?;
        if !enabled || r.version != version {
            self.remove(key);
            return None;
        }
        let record = self.entries.get_mut(key)?;
        self.order.remove(&record.used);
        self.clock += 1;
        record.used = self.clock;
        self.order.insert(self.clock, key.clone());
        Some(&mut record.value)
    }
}

impl Version {
    pub(super) fn read(path: &Path) -> Option<Self> {
        let meta = path.metadata().ok()?;
        if !meta.is_file() {
            return None;
        }
        let modified = meta
            .modified()
            .ok()?
            .duration_since(std::time::UNIX_EPOCH)
            .ok()?
            .as_nanos() as i64;
        #[cfg(unix)]
        let changed = {
            use std::os::unix::fs::MetadataExt;
            meta.ctime()
                .saturating_mul(1_000_000_000)
                .saturating_add(meta.ctime_nsec())
        };
        #[cfg(not(unix))]
        let changed = 0;
        Some(Self {
            modified,
            changed,
            bytes: meta.len() as i64,
        })
    }
}

pub(super) fn video_budget(workers: usize) -> usize {
    let available = std::fs::read_to_string("/proc/meminfo")
        .ok()
        .and_then(|info| {
            info.lines()
                .find(|s| s.starts_with("MemAvailable:"))
                .and_then(|s| s.split_whitespace().nth(1)?.parse::<usize>().ok())
        });
    let Some(kib) = available else {
        return 256 << 20;
    };
    let share = kib / workers.max(1) / 8;
    [256, 128, 64, 32, 16]
        .into_iter()
        .find(|mb| mb * 1024 <= share)
        .unwrap_or(0)
        << 20
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn evict_by_cost_in_access_order() {
        let mut cache = Lru::new(10);
        let v = Version::default();
        cache.insert("a", v, 1, 3);
        cache.insert("b", v, 2, 5);
        assert_eq!(cache.get(&"a", v, true), Some(&1));
        cache.insert("c", v, 3, 6);
        assert_eq!(cache.retained, 9);
        assert_eq!(cache.get(&"b", v, true), None);
        cache.resize(6);
        assert_eq!(cache.get(&"a", v, true), None);
        assert_eq!(cache.get(&"c", Version { modified: 1, ..v }, true), None);
        assert_eq!(cache.retained, 0);
    }
}
