use super::*;

impl Batch {
    fn set_x(&mut self, id: Id, x: f64) -> Result<()> {
        self.property(id, "x", Some(Value::Number(x)), &Uniforms::default())
    }
    fn commit(mut self, g: &mut Graph) {
        self.finish(g);
        *g = self.next;
    }
}

#[test]
fn a_single_edit_keeps_3333_unchanged_payloads_and_the_old_frame() {
    let mut g = Graph::new();
    let mut b = g.batch();
    for id in 1..=3334 {
        b.create(id, "Text", "").unwrap();
        b.set_x(id, 0.).unwrap();
    }
    b.commit(&mut g);
    let snapshot = g.clone();
    let mut b = g.batch();
    b.set_x(1, 10.).unwrap();
    b.commit(&mut g);
    assert_eq!(g.copies, 1);
    assert!(std::ptr::eq(g.node(2).unwrap(), snapshot.node(2).unwrap()));
    let mut rejected = g.batch();
    rejected.set_x(1, 20.).unwrap();
    assert!(rejected.set_x(999999, 20.).is_err());
    drop(rejected);
    assert_eq!(g.node(1).unwrap().props["x"], Value::Number(10.));
    assert_eq!(snapshot.node(1).unwrap().props["x"], Value::Number(0.));
}

#[test]
fn parent_changes_are_atomic_and_share_moved_nodes() {
    let mut g = Graph::new();
    let mut b = g.batch();
    let (a, second, c, leaf) = (1, 2, 3, 4);
    for id in [a, second, c, leaf] {
        b.create(id, "Group", "").unwrap();
    }
    b.insert(a, second, None).unwrap();
    b.insert(a, c, Some(second)).unwrap();
    b.insert(c, leaf, None).unwrap();
    b.commit(&mut g);
    let snapshot = g.clone();
    let mut b = g.batch();
    b.insert(a, second, Some(c)).unwrap();
    b.insert(a, second, Some(second)).unwrap();
    b.insert(second, c, None).unwrap();
    b.commit(&mut g);
    assert_eq!(g.node(a).unwrap().children, [second]);
    assert_eq!(g.node(second).unwrap().children, [c]);
    assert_eq!(snapshot.node(a).unwrap().children, [c, second]);
    assert!(snapshot.node(second).unwrap().children.is_empty());
    for id in [c, leaf] {
        assert!(std::ptr::eq(
            g.node(id).unwrap(),
            snapshot.node(id).unwrap()
        ));
    }
    let mut b = g.batch();
    b.detach(leaf).unwrap();
    assert!(b.insert(c, a, None).is_err());
    drop(b);
    assert_eq!(g.node(c).unwrap().children, [leaf]);
    assert!(g.batch().insert(a, leaf, Some(c)).is_err());
    let mut b = g.batch();
    b.detach(leaf).unwrap();
    b.detach(leaf).unwrap();
    b.remove(second).unwrap();
    b.commit(&mut g);
    assert!(g.node(a).unwrap().children.is_empty());
    assert!(g.node(leaf).is_ok() && g.node(second).is_err() && g.node(c).is_err());
    assert_eq!(snapshot.node(c).unwrap().children, [leaf]);
}

#[test]
fn stale_handles_cannot_access_replacements_and_vacancies_are_snapshot_local() {
    let mut g = Graph::new();
    let mut b = g.batch();
    let root = b.create(1, "Group", "").unwrap();
    let first = b.create(2, "Text", "").unwrap();
    let second = b.create(3, "Text", "").unwrap();
    b.insert(1, 3, None).unwrap();
    b.insert(1, 2, None).unwrap();
    b.commit(&mut g);
    let mut b = g.batch();
    b.remove(1).unwrap();
    b.commit(&mut g);
    assert_eq!(g.native, 0);
    let snapshot = g.clone();
    let mut b = g.batch();
    let reused = b.create(1, "Group", "").unwrap();
    assert_eq!(reused.index(), root.index());
    assert_eq!(reused.generation(), root.generation() + 1);
    assert_eq!(snapshot.batch().create(1, "Text", "").unwrap(), reused);
    b.commit(&mut g);
    let mut rejected = g.batch();
    rejected.create(4, "Text", "").unwrap();
    rejected.remove(1).unwrap();
    assert!(rejected.detach(2).is_err());
    drop(rejected);
    assert!(g.get(reused).is_some() && g.get(root).is_none() && g.node(4).is_err());
    let mut b = g.batch();
    let left = b.create(4, "Text", "").unwrap();
    let right = b.create(5, "Text", "").unwrap();
    assert_eq!(left.index(), first.index());
    assert_eq!(right.index(), second.index());
    b.insert(1, 4, None).unwrap();
    b.insert(1, 5, None).unwrap();
    b.commit(&mut g);
    assert!(g.get(first).is_none() && g.get(second).is_none());
    assert!(g.batch().insert(1, 4, Some(3)).is_err());
    assert_eq!(g.node(1).unwrap().children, [4, 5]);
}

#[test]
fn final_values_determine_the_revisions() {
    let mut g = Graph::new();
    let mut b = g.batch();
    b.create(1, "Group", "").unwrap();
    b.create(2, "Text", "").unwrap();
    b.insert(0, 1, None).unwrap();
    b.insert(1, 2, None).unwrap();
    b.set_x(1, 0.).unwrap();
    b.commit(&mut g);
    let initial = g.slot(2).unwrap().revisions;
    let mut b = g.batch();
    b.set_x(1, 10.).unwrap();
    b.set_x(1, 0.).unwrap();
    b.commit(&mut g);
    assert_eq!(g.slot(2).unwrap().revisions, initial);
    let mut b = g.batch();
    b.set_x(1, 10.).unwrap();
    b.commit(&mut g);
    let next = g.slot(2).unwrap().revisions;
    assert!(next.context > initial.context);
    assert_eq!(
        Revisions {
            context: initial.context,
            ..next
        },
        initial
    );
    assert!(g.batch().remove(ROOT).is_err());
}
