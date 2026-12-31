use eframe::egui::*;
use serde_json::Value;
use std::{
    collections::VecDeque,
    path::{Path, PathBuf},
};

pub fn project_files(file: &Path) -> (PathBuf, Vec<PathBuf>) {
    let dir = file.parent().unwrap();
    let root = dir
        .ancestors()
        .find(|p| p.join(".layercake-project").exists() || p.join("CMakeLists.txt").is_file());
    let base = root.unwrap_or(dir);
    let mut files = vec![file.to_owned()];
    let mut todo = vec![base.to_owned()];
    while let Some(folder) = todo.pop() {
        for entry in folder.read_dir().into_iter().flatten().flatten() {
            let name = entry.file_name();
            let name = name.to_string_lossy();
            if name.starts_with('.') {
                continue;
            }
            let path = entry.path();
            if root.is_some()
                && entry.file_type().is_ok_and(|t| t.is_dir())
                && !matches!(&*name, "dist" | "out" | "result" | "target")
                && !name.starts_with("build")
                && !path.join(".layercake-library").is_file()
            {
                todo.push(path);
            } else if path != file && name.ends_with(".lua") && path.is_file() {
                files.push(path);
            }
        }
    }
    files[1..].sort_by_cached_key(|f| {
        (
            f.file_name().unwrap().to_string_lossy().to_lowercase(),
            f.clone(),
        )
    });
    (base.to_owned(), files)
}
#[derive(Default)]
pub struct Inspector {
    root: PathBuf,
    files: Vec<PathBuf>,
    query: String,
    history: VecDeque<(u32, f32)>,
    log: VecDeque<String>,
}
impl Inspector {
    pub fn project(&mut self, ui: &mut Ui, current: &Path) -> Option<PathBuf> {
        let mut selected = None;
        ui.menu_button("Project", |ui| {
            ui.set_width(380.);
            if self.files.is_empty() || ui.button("Refresh compositions").clicked() {
                (self.root, self.files) = project_files(current);
            }
            ui.label(format!(
                "{} compositions · {}",
                self.files.len(),
                self.root.file_name().unwrap_or_default().to_string_lossy()
            ));
            ui.add(
                TextEdit::singleline(&mut self.query)
                    .hint_text("Find a Lua composition…")
                    .desired_width(f32::INFINITY),
            );
            let query = self.query.to_lowercase();
            let paths = self
                .files
                .iter()
                .filter(|p| query.is_empty() || p.to_string_lossy().to_lowercase().contains(&query))
                .collect::<Vec<_>>();
            ScrollArea::vertical().max_height(355.).show_rows(
                ui,
                ui.spacing().interact_size.y,
                paths.len(),
                |ui, range| {
                    for path in &paths[range] {
                        let relative = path.strip_prefix(&self.root).unwrap_or(path);
                        if ui
                            .add(
                                Button::selectable(
                                    path.as_path() == current,
                                    relative.display().to_string(),
                                )
                                .truncate(),
                            )
                            .on_hover_text(path.display().to_string())
                            .clicked()
                        {
                            selected = Some((*path).clone());
                            ui.close();
                        }
                    }
                },
            );
        });
        selected
    }
    pub fn note(&mut self, message: &str) {
        if !message.is_empty() && self.log.back().is_none_or(|s| s != message) {
            if self.log.len() >= 250 {
                self.log.pop_front();
            }
            self.log.push_back(message.into());
        }
    }
    pub fn diagnostics(&mut self, ui: &mut Ui) {
        ui.horizontal(|ui| {
            if ui.button("Copy log").clicked() {
                ui.ctx()
                    .copy_text(self.log.iter().cloned().collect::<Vec<_>>().join("\n"));
            }
            if ui.button("Clear").clicked() {
                self.log.clear();
            }
        });
        for message in self.log.iter().rev() {
            ui.label(message);
            ui.separator();
        }
    }
    pub fn record(&mut self, header: &Value) {
        if let Some(ms) = header["metrics"]["total"].as_f64() {
            if self.history.len() >= 240 {
                self.history.pop_front();
            }
            self.history.push_back((
                header["frame"].as_u64().unwrap_or_default() as u32,
                ms as f32,
            ));
        }
        if let Some(e) = header["inspectionError"].as_str() {
            self.note(e);
        }
    }
    pub fn stats(&mut self, ui: &mut Ui, fps: u32) {
        if self.history.is_empty() {
            return;
        }
        let mut values = self.history.iter().map(|v| v.1).collect::<Vec<_>>();
        values.sort_by(f32::total_cmp);
        let avg = values.iter().sum::<f32>() / values.len() as f32;
        let max = *values.last().unwrap();
        let p95 = values[(values.len() * 95).div_ceil(100) - 1];
        ui.horizontal(|ui| {
            ui.strong(format!("{} frames", values.len()));
            if ui.small_button("Clear").clicked() {
                self.history.clear();
            }
        });
        ui.label(format!(
            "Mean {avg:.2} ms · P95 {p95:.2} ms · Max {max:.2} ms"
        ));
        let (rect, response) =
            ui.allocate_exact_size(vec2(ui.available_width(), 90.), Sense::hover());
        let p = ui.painter_at(rect);
        let budget = 1000. / fps as f32;
        let y = |ms: f32| rect.bottom() - ms / max.max(budget) * rect.height();
        let dx = rect.width() / self.history.len().max(1) as f32;
        p.rect_filled(rect, 4., ui.visuals().extreme_bg_color);
        for (i, (_, ms)) in self.history.iter().enumerate() {
            let x = rect.left() + i as f32 * dx;
            p.rect_filled(
                Rect::from_x_y_ranges(x..=x + dx.min(6.), y(*ms)..=rect.bottom()),
                0.,
                if *ms > budget {
                    Color32::LIGHT_RED
                } else {
                    Color32::LIGHT_BLUE
                },
            );
        }
        p.hline(
            rect.x_range(),
            y(budget),
            Stroke::new(1.0f32, Color32::GOLD),
        );
        if let Some(pos) = response.hover_pos()
            && let Some((f, ms)) = self.history.get(((pos.x - rect.left()) / dx) as usize)
        {
            response.on_hover_text(format!("Frame {} · {ms:.2} ms", f + 1));
        }
    }
}
fn tree(ui: &mut Ui, layers: &Value, selected: &mut String) {
    for layer in layers.as_array().into_iter().flatten() {
        let id = layer["id"].as_str().unwrap_or("");
        let kind = layer["type"].as_str().unwrap_or("Layer");
        let name = layer["label"]
            .as_str()
            .filter(|s| !s.is_empty())
            .unwrap_or(kind);
        let row = |ui: &mut Ui, selected: &mut String| {
            if ui
                .selectable_label(*selected == id, name)
                .on_hover_text(format!("{kind} · {id}"))
                .clicked()
            {
                *selected = id.into();
            }
        };
        if layer["children"].as_array().is_some_and(|a| !a.is_empty()) {
            collapsing_header::CollapsingState::load_with_default_open(
                ui.ctx(),
                ui.make_persistent_id(id),
                kind == "Scene",
            )
            .show_header(ui, |ui| row(ui, selected))
            .body(|ui| tree(ui, &layer["children"], selected));
        } else {
            row(ui, selected);
        }
    }
}
pub fn layers(ui: &mut Ui, data: &Value, selected: &mut String) -> bool {
    let old = selected.clone();
    tree(ui, &data["layers"], selected);
    if data["selected"] == *selected {
        ui.separator();
        ui.heading("Properties");
        for p in data["properties"].as_array().into_iter().flatten() {
            let label = p["label"]
                .as_str()
                .filter(|s| !s.is_empty())
                .unwrap_or(p["name"].as_str().unwrap_or(""));
            ui.strong(label)
                .on_hover_text(format!("{} · {}\n{}", p["group"], p["name"], p["source"]));
            ui.weak(format!(
                "{}  {}",
                p["type"].as_str().unwrap_or(""),
                p["control"].as_str().unwrap_or("")
            ));
            ui.label(p["value"].as_str().unwrap_or(""));
        }
    }
    ui.separator();
    ui.heading("Resources");
    let list = data["resources"]
        .as_array()
        .map(Vec::as_slice)
        .unwrap_or_default();
    let missing = list.iter().filter(|r| r["status"] == "Missing").count();
    ui.weak(format!("{} total · {missing} missing", list.len()));
    for r in list {
        ui.separator();
        let status = r["status"].as_str().unwrap_or("");
        ui.colored_label(
            if status == "Ready" {
                Color32::LIGHT_GREEN
            } else {
                Color32::LIGHT_RED
            },
            format!("{} · {status}", r["kind"].as_str().unwrap_or("")),
        );
        ui.label(r["path"].as_str().unwrap_or(""));
        if let Some(bytes) = r["bytes"].as_u64() {
            ui.weak(format!("{bytes} bytes"));
        }
        ui.weak(format!(
            "{} · {} references",
            r["usedBy"].as_str().unwrap_or(""),
            r["references"]
        ));
    }
    old != *selected
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn discovery_respects_project_root() {
        let dir = tempfile::tempdir().unwrap();
        let file = dir.path().join("first.lua");
        std::fs::write(&file, "").unwrap();
        for name in ["scenes", "target", "build-native", ".cache", "library"] {
            let sub = dir.path().join(name);
            std::fs::create_dir(&sub).unwrap();
            std::fs::write(sub.join("second.lua"), "").unwrap();
        }
        std::fs::write(dir.path().join("library/.layercake-library"), "").unwrap();
        assert_eq!(project_files(&file).1.len(), 1);
        std::fs::write(dir.path().join(".layercake-project"), "").unwrap();
        assert_eq!(
            project_files(&file).1,
            vec![file, dir.path().join("scenes/second.lua")]
        );
    }
}
