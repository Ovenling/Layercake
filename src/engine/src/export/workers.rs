//! Workers share an immutable plan. Lua, decoders, and the graphics device
//! live on their owning threads. The consumer drains bounded channels in
//! timeline order and dropping those channels cancels outstanding producers.
use super::{
    schedule,
    sequence::{Plan, Rendered, Timeline},
};
use std::sync::mpsc::{SyncSender, sync_channel};

type Result<T> = std::result::Result<T, String>;
type Block = (Rendered, i64);

fn end_of_hold(plan: &Plan, n: i64) -> i64 {
    let pos = plan.stills.partition_point(|s| s.last < n);
    plan.stills
        .get(pos)
        .filter(|s| s.first <= n)
        .map_or(n, |s| s.last.min(plan.last))
}
fn produce(
    plan: &Plan,
    assignment: schedule::Assignment,
    step: i64,
    out: &SyncSender<Result<Block>>,
) -> Result<()> {
    let mut worker = Timeline::load(plan, assignment.first)?;
    let mut n = assignment.first;
    while n <= assignment.last {
        let last = end_of_hold(plan, n);
        let frame = worker.render(plan, n)?;
        if out.send(Ok((frame, last))).is_err() {
            break;
        }
        let Some(next) = last.checked_add(step) else {
            break;
        };
        n = next;
    }
    Ok(())
}
pub(super) fn run(
    plan: &Plan,
    first: &mut Timeline,
    mut emit: impl FnMut(Rendered, i64) -> Result<()>,
) -> Result<()> {
    let alternate = plan.stills.is_empty();
    let assignments = schedule::partition(
        plan.request.first,
        plan.last,
        plan.workers as i32,
        &plan.stills,
        alternate,
    );
    let step = if alternate {
        assignments.len() as i64
    } else {
        1
    };
    std::thread::scope(|scope| {
        let mut readers = Vec::new();
        for &task in assignments.iter().skip(1) {
            let (out, rx) = sync_channel(plan.depth.saturating_sub(1));
            std::thread::Builder::new()
                .name(format!("render-{}", task.first))
                .stack_size(8 << 20)
                .spawn_scoped(scope, move || {
                    if let Err(e) = produce(plan, task, step, &out) {
                        let _ = out.send(Err(e));
                    }
                })
                .map_err(|e| format!("Cannot start render worker: {e}"))?;
            readers.push(rx);
        }
        let mut n = plan.request.first;
        let mut i = 0;
        while n <= plan.last {
            let (frame, last) = if i == 0 {
                (first.render(plan, n)?, end_of_hold(plan, n))
            } else {
                readers[i - 1]
                    .recv()
                    .map_err(|_| "Render worker disconnected")??
            };
            if frame.frame != n || last < n || last > plan.last {
                return Err("Out-of-order frame from render worker".into());
            }
            emit(frame, last)?;
            n = last + 1;
            if alternate {
                i = (i + 1) % assignments.len()
            } else if n > assignments[i].last {
                i += 1
            }
        }
        Ok(())
    })
}
