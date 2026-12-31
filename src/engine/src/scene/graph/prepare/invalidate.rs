use super::*;
impl Graph {
    // Group and sibling edits can move a draw without touching its properties.
    // On a reorder, the former first item must also lose its effective bounds.
    pub(super) fn invalidate_layout(&mut self, next: Bounds) {
        let old = self.cache.bounds;
        let mut batch = None;
        for (before, after, from, to) in [
            (
                old.first_rectangle,
                next.first_rectangle,
                old.rectangle,
                next.rectangle,
            ),
            (old.first_text, next.first_text, old.text, next.text),
        ] {
            let mut mask = 0;
            if before != after || from.width != to.width || from.height != to.height {
                mask |= schema::LAYOUT;
            }
            if before != after || from.x != to.x || from.y != to.y {
                mask |= schema::CONTEXT;
            }
            if mask == 0 {
                continue;
            }
            for handle in before
                .into_iter()
                .chain(after.filter(|h| Some(*h) != before))
            {
                let Some(slot) = self.get(handle) else {
                    continue;
                };
                let Some(draw) = self
                    .cache
                    .entries
                    .get(handle.index())
                    .filter(|entry| entry.handle == Some(handle))
                    .and_then(|entry| entry.draw.as_ref())
                else {
                    continue;
                };
                let mut change = mask;
                if slot.revisions.layout != draw.revisions.layout {
                    change &= !schema::LAYOUT;
                }
                if slot.revisions.context != draw.revisions.context {
                    change &= !schema::CONTEXT;
                }
                if change != 0 {
                    let id = slot.data.as_ref().unwrap().id;
                    let b = batch.get_or_insert_with(|| self.batch());
                    b.dirty.entry(id).or_default().changes |= change;
                }
            }
        }
        if let Some(mut b) = batch {
            b.propagate();
            b.next.copies = self.copies;
            *self = b.next;
        }
    }
}
