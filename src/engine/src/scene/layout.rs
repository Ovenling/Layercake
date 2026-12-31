//! Layout in scene units. Nodes arrive in breadth-first order so each parent
//! can lay out a contiguous run of children without recursion.
use crate::geometry::Rect;

#[derive(Clone, Copy, Default, PartialEq)]
enum Mode {
    #[default]
    Absolute,
    Flex,
    Stack,
    Grid,
}
#[derive(Clone, Copy, Default, PartialEq)]
enum Direction {
    #[default]
    Row,
    Column,
}
#[derive(Clone, Copy, Default)]
enum Justify {
    #[default]
    Start,
    Center,
    End,
    SpaceBetween,
}
#[derive(Clone, Copy, Default, PartialEq)]
enum Align {
    #[default]
    Start,
    Center,
    End,
    Stretch,
}

#[derive(Clone, Copy, Default)]
struct Style {
    mode: Mode,
    direction: Direction,
    justify: Justify,
    align: Align,
    rect: Rect,
    padding: f64,
    gap: f64,
    columns: i32,
}

#[derive(Default, Clone, Copy)]
struct Item {
    style: Style,
    intrinsic_width: f64,
    intrinsic_height: f64,
    children: usize,
    bounds: Rect,
}

fn extent(explicit: f64, intrinsic: f64, available: f64) -> f64 {
    if explicit > 0. {
        explicit
    } else if intrinsic > 0. {
        intrinsic
    } else {
        available
    }
}

impl Item {
    fn width(&self, available: f64) -> f64 {
        extent(self.style.rect.width, self.intrinsic_width, available)
    }
    fn height(&self, available: f64) -> f64 {
        extent(self.style.rect.height, self.intrinsic_height, available)
    }
    fn place(&mut self, content: Rect) {
        self.bounds = Rect {
            x: content.x + self.style.rect.x,
            y: content.y + self.style.rect.y,
            width: self.width(content.width),
            height: self.height(content.height),
        };
    }
    fn content(&self) -> Rect {
        let p = self.style.padding.max(0.);
        Rect {
            x: self.bounds.x + p,
            y: self.bounds.y + p,
            width: self.bounds.width - p - p,
            height: self.bounds.height - p - p,
        }
    }
}

fn flex(style: Style, content: Rect, children: &mut [Item]) {
    let row = style.direction == Direction::Row;
    let main = |item: &Item| if row { item.width(0.) } else { item.height(0.) };
    let (main_space, cross_space, mut cursor, origin) = if row {
        (content.width, content.height, content.x, content.y)
    } else {
        (content.height, content.width, content.y, content.x)
    };
    let gaps = children.len().saturating_sub(1) as f64;
    let mut gap = style.gap;
    let occupied = children.iter().map(main).sum::<f64>() + gap * gaps;
    let remaining = (main_space - occupied).max(0.);
    match style.justify {
        Justify::Center => cursor += remaining / 2.,
        Justify::End => cursor += remaining,
        Justify::SpaceBetween if gaps > 0. => gap += remaining / gaps,
        _ => {}
    }
    for item in children {
        let size = main(item);
        let (explicit, intrinsic) = if row {
            (item.style.rect.height, item.intrinsic_height)
        } else {
            (item.style.rect.width, item.intrinsic_width)
        };
        let cross = if style.align == Align::Stretch && explicit <= 0. {
            cross_space
        } else {
            extent(explicit, intrinsic, cross_space)
        };
        let at = origin
            + match style.align {
                Align::Center => (cross_space - cross) / 2.,
                Align::End => cross_space - cross,
                _ => 0.,
            };
        item.bounds = if row {
            Rect {
                x: cursor,
                y: at,
                width: size,
                height: cross,
            }
        } else {
            Rect {
                x: at,
                y: cursor,
                width: cross,
                height: size,
            }
        };
        cursor += size + gap;
    }
}

fn grid(style: Style, content: Rect, children: &mut [Item]) -> Result<(), &'static str> {
    if style.columns <= 0 {
        return Err("Grid layout requires a positive grid column count.");
    }
    let columns = f64::from(style.columns);
    let cell = ((content.width - style.gap * (columns - 1.)) / columns).max(0.);
    let mut y = content.y;
    for row in children.chunks_mut(style.columns as usize) {
        let height = row.iter().map(|item| item.height(0.)).fold(0., f64::max);
        for (i, item) in row.iter_mut().enumerate() {
            item.bounds = Rect {
                x: content.x + i as f64 * (cell + style.gap),
                y,
                width: item.width(cell),
                height: item.height(height),
            };
        }
        y += height + style.gap;
    }
    Ok(())
}

fn resolve(items: &mut [Item], width: f64, height: f64) -> Result<(), &'static str> {
    if items.is_empty() || width <= 0. || height <= 0. {
        return Err("Layout requires a root node and positive viewport dimensions.");
    }
    items[0].place(Rect {
        width,
        height,
        ..Rect::default()
    });
    let mut start = 1;
    for index in 0..items.len() {
        let parent = items[index];
        if index >= start || parent.children > items.len() - start {
            return Err("Invalid layout tree.");
        }
        let children = &mut items[start..start + parent.children];
        let content = parent.content();
        match parent.style.mode {
            Mode::Absolute | Mode::Stack => {
                children.iter_mut().for_each(|child| child.place(content))
            }
            Mode::Flex => flex(parent.style, content, children),
            Mode::Grid => grid(parent.style, content, children)?,
        }
        start += parent.children;
    }
    Ok(())
}

fn set_modes(style: &mut Style, mode: &str, direction: &str, justify: &str, align: &str) {
    style.mode = match mode {
        "flex" => Mode::Flex,
        "grid" => Mode::Grid,
        "stack" => Mode::Stack,
        _ => Mode::Absolute,
    };
    style.direction = if direction == "column" {
        Direction::Column
    } else {
        Direction::Row
    };
    style.justify = match justify {
        "center" => Justify::Center,
        "end" => Justify::End,
        "space-between" => Justify::SpaceBetween,
        _ => Justify::Start,
    };
    style.align = match align {
        "center" => Align::Center,
        "end" => Align::End,
        "stretch" => Align::Stretch,
        _ => Align::Start,
    };
}

pub(super) struct Group<'a> {
    pub mode: &'a str,
    pub direction: &'a str,
    pub justify: &'a str,
    pub align: &'a str,
    pub bounds: Rect,
    pub padding: f64,
    pub gap: f64,
    pub columns: i32,
}

impl Group<'_> {
    pub fn resolve(&self, rectangle: Rect, text: Rect) -> Result<(Rect, Rect), &'static str> {
        if self.mode.is_empty() {
            return Ok((rectangle, text));
        }
        let mut style = Style {
            rect: self.bounds,
            padding: self.padding,
            gap: self.gap,
            columns: self.columns,
            ..Style::default()
        };
        set_modes(
            &mut style,
            self.mode,
            self.direction,
            self.justify,
            self.align,
        );
        let mut nodes = [Item::default(); 3];
        nodes[0].style = style;
        nodes[0].children = 2;
        nodes[1].style.rect = rectangle;
        nodes[2].style.rect = text;
        resolve(&mut nodes, self.bounds.width, self.bounds.height)?;
        Ok((nodes[1].bounds, nodes[2].bounds))
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn nested_grid_and_column_flex_resolve_intrinsic_sizes_and_padding() {
        let mut nodes = [Item::default(); 6];
        nodes[0].children = 2;
        nodes[0].style = Style {
            mode: Mode::Grid,
            columns: 2,
            gap: 6.,
            padding: 2.,
            ..Style::default()
        };
        nodes[1].children = 2;
        nodes[1].style = Style {
            mode: Mode::Flex,
            direction: Direction::Column,
            justify: Justify::SpaceBetween,
            align: Align::Stretch,
            ..Style::default()
        };
        nodes[2].intrinsic_height = 80.;
        nodes[3].intrinsic_height = 30.;
        nodes[3].intrinsic_width = 12.;
        nodes[4].style.rect.height = 20.;
        nodes[4].style.mode = Mode::Stack;
        nodes[4].children = 1;
        nodes[5].style.rect.x = 1.5;
        resolve(&mut nodes, 210., 100.).unwrap();
        assert_eq!(nodes[2].bounds.x, 108.);
        assert_eq!(
            nodes[3].bounds,
            Rect {
                x: 2.,
                y: 2.,
                width: 100.,
                height: 30.
            }
        );
        assert_eq!(
            nodes[5].bounds,
            Rect {
                x: 3.5,
                y: 62.,
                width: 100.,
                height: 20.
            }
        );
        nodes[0].style.columns = 0;
        assert!(resolve(&mut nodes, 210., 100.).is_err());
    }
    #[test]
    fn flex_alignment_and_single_child_justification() {
        let mut nodes = [Item::default(); 2];
        nodes[0].style.mode = Mode::Flex;
        nodes[0].children = 1;
        nodes[1].intrinsic_width = 10.;
        nodes[1].intrinsic_height = 25.;
        for (justify, align, x, y) in [
            (Justify::Center, Align::Center, 45., 12.5),
            (Justify::End, Align::End, 90., 25.),
            (Justify::SpaceBetween, Align::Start, 0., 0.),
        ] {
            nodes[0].style.justify = justify;
            nodes[0].style.align = align;
            resolve(&mut nodes, 100., 50.).unwrap();
            assert_eq!(
                nodes[1].bounds,
                Rect {
                    x,
                    y,
                    width: 10.,
                    height: 25.
                }
            );
        }
        nodes[1].children = 1;
        assert!(resolve(&mut nodes, 100., 50.).is_err());
    }
}
