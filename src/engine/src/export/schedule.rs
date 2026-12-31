//! Inclusive frame intervals. A still range must stay in one worker, even
//! when only part of it falls inside the export.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(super) struct Still {
    pub first: i64,
    pub last: i64,
}
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(super) struct Assignment {
    pub first: i64,
    pub last: i64,
    pub unique: i64,
}

#[cfg(test)]
pub(super) fn source(first: i64, frame: i64, stills: &[Still]) -> i64 {
    stills
        .iter()
        .find(|s| s.first <= frame && frame <= s.last)
        .map_or(frame, |s| first.max(s.first))
}

pub(super) fn validate(stills: &[Still]) -> Result<(), String> {
    let mut ordered = stills.to_vec();
    ordered.sort_by_key(|s| (s.first, s.last));
    for (i, s) in ordered.iter().enumerate() {
        if s.first < 0 || s.last < s.first {
            return Err(format!(
                "Preflight failed: still range {}:{} must be non-negative and ordered.",
                s.first, s.last
            ));
        }
        if i > 0 && s.first <= ordered[i - 1].last {
            let prev = ordered[i - 1];
            return Err(format!(
                "Preflight failed: still ranges {}:{} and {}:{} overlap.",
                prev.first, prev.last, s.first, s.last
            ));
        }
    }
    Ok(())
}

pub(super) fn partition(
    first: i64,
    last: i64,
    workers: i32,
    stills: &[Still],
    streaming: bool,
) -> Vec<Assignment> {
    if first < 0 || last < first || last == i64::MAX {
        return vec![];
    }
    let frames = last - first + 1;
    let count = i64::from(workers.clamp(1, 64)).min(frames);
    if streaming {
        // Alternating workers supply a bounded queue to a single encoder.
        return (0..count)
            .map(|i| {
                let start = first + i;
                let unique = 1 + (last - start) / count;
                Assignment {
                    first: start,
                    last: start + (unique - 1) * count,
                    unique,
                }
            })
            .collect();
    }
    // Count rasterizations, not output frames. Advance across each run of
    // duplicates once, with storage proportional to the number of stills.
    let mut runs: Vec<_> = stills
        .iter()
        .map(|s| Still {
            first: first.max(s.first),
            last: last.min(s.last),
        })
        .filter(|s| s.last > s.first)
        .collect();
    runs.sort_by_key(|s| s.first);
    let mut left = frames - runs.iter().map(|s| s.last - s.first).sum::<i64>();
    let n = count.min(left);
    let mut runs = runs.into_iter().peekable();
    let mut start = first;
    (0..n)
        .map(|i| {
            let remaining = n - i;
            let unique = left / remaining + i64::from(left % remaining != 0);
            let mut end = start + (unique - 1);
            while let Some(s) = runs.next_if(|s| s.first <= end) {
                end += s.last - s.first;
            }
            let a = Assignment {
                first: start,
                last: end,
                unique,
            };
            start = end + 1;
            left -= unique;
            a
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn partitions_never_split_a_hold() {
        let runs = [
            Still {
                first: 20,
                last: 32,
            },
            Still { first: 2, last: 8 },
            Still {
                first: 10,
                last: 14,
            },
        ];
        for start in 0..35 {
            for end in start..37 {
                for count in 1..=9 {
                    let ranges = partition(start, end, count, &runs, false);
                    let mut next = start;
                    for a in ranges {
                        assert_eq!(next, a.first);
                        assert_eq!(source(start, a.first, &runs), a.first);
                        assert_eq!(
                            (a.first..=a.last)
                                .filter(|&n| source(start, n, &runs) == n)
                                .count() as i64,
                            a.unique
                        );
                        next = a.last + 1;
                    }
                    assert_eq!(next, end + 1);
                }
            }
        }
    }
    #[test]
    fn staggered_workers_and_validation() {
        assert_eq!(
            partition(2, 10, 4, &[], true)
                .iter()
                .map(|a| a.last)
                .collect::<Vec<_>>(),
            [10, 7, 8, 9]
        );
        assert!(validate(&[Still { first: 1, last: 4 }, Still { first: 4, last: 9 }]).is_err());
        assert!(validate(&[Still { first: 2, last: 1 }]).is_err());
        assert_eq!(partition(0, i32::MAX as i64, 8, &[], false).len(), 8);
    }
}
