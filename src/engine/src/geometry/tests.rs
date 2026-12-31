use super::*;

#[test]
fn cubic_length_speed_and_trim_match_published_motion() {
    let path = Path::svg("M0 0C0 100 100 100 100 0").unwrap();
    assert!((path.length() - 200.07671634821278).abs() < 1e-9);
    assert!(
        path.sample(0.25, true)
            .point
            .near(pt(10.591658666806737, 48.356_840_815_561_5))
    );
    assert_eq!(path.sample(0.25, false).point, pt(15.625, 56.25));
    let cut = path.trim(0.25, 0.75);
    assert_eq!(cut.elements().len(), 4);
    assert!(cut.current().near(path.sample(0.75, true).point));
    assert_eq!(path.bounds().height, 75.);
}

fn near(a: f64, b: f64) {
    assert!((a - b).abs() < 1e-8, "{a} != {b}");
}

fn svg(source: &str) -> Path {
    Path::svg(source).unwrap()
}

#[test]
fn svg_repeats_smooth_controls_and_resets_after_close() {
    let relative = svg("m1e1,-.5 1.5.5h+2v3c1,2 3,4 5,6s7,8 9,10q2 3 4 5t6 7z m3-4 5 6");
    let explicit = svg(
        "M10 -.5L11.5 0L13.5 0L13.5 3C14.5 5 16.5 7 18.5 9C20.5 11 25.5 17 27.5 19Q29.5 22 31.5 24Q33.5 26 37.5 31Z M13 -4.5L18 1.5",
    );
    assert_eq!(relative.encode(), explicit.encode());
    let reset = svg("M2 3Q4 5 6 7L8 9T10 11S12 13 14 15");
    assert_eq!(
        reset.encode(),
        svg("M2 3Q4 5 6 7L8 9Q8 9 10 11C10 11 12 13 14 15").encode()
    );
}

#[test]
fn svg_arcs_read_compact_flags_and_correct_radii() {
    // Adjacent flags in the bundled icons are separate single digits,
    // including when followed immediately by a positive coordinate.
    let tight = svg("M20.001 19A2 2 0 0022 17V5a2 2 0 00-1.999-2");
    assert_eq!(
        tight.encode(),
        svg("M20.001 19A2 2 0 0 0 22 17V5a2 2 0 0 0 -1.999 -2").encode()
    );
    let upper = svg("M0 0 A1 1 0 0110 0");
    assert_eq!(upper.elements().len(), 7);
    near(upper.bounds().y, -5.);
    near(svg("M0 0 a-5 -5 0 00 10 0").bounds().height, 5.);
    assert_eq!(svg("M1 2A1 0 45 0 0 4 6A4 4 0 1 0 4 6").length(), 5.);
    let small = svg("M1 3 A20 10 37 0 1 4 1");
    let large = svg("M1 3 A20 10 37 1 1 4 1");
    assert!(large.length() > small.length() * 10.);
    assert_eq!(large.current(), pt(4., 1.));
    assert_eq!(svg("M0 0A1.21 1.21 0 0 1 1.712 0").elements().len(), 4);
}

#[test]
fn malformed_commands_never_add_an_incomplete_curve() {
    for invalid in [
        "L1 2",
        "M1",
        "M0,0,",
        "M0 0L1,,2",
        "M0 0 H1e",
        "M0 0H1e900",
        "M0 0 A1 2 3 2 0 4 5",
        "M0 0 Z1",
        "M0 0 R1 2",
        "M0 0\0L3 4",
        "M0 0 C1 2 3 Q4 5 6 7",
    ] {
        assert!(Path::svg(invalid).is_err(), "{invalid}");
    }
    let prefix = Path::svg("M4 2 H10 C2 3").unwrap_err();
    assert_eq!(prefix.encode(), svg("M4 2H10").encode());
}

#[test]
fn native_elements_roundtrip_without_accepting_truncated_triples() {
    let mut path = svg("M0 0Q5 20 10 0Z M1 1V9H9Z");
    path.edit().winding = true;
    let encoded = path.encode().clone();
    let decoded = Path::decode(&encoded).unwrap();
    assert_eq!(&encoded, decoded.encode());
    assert!(decoded.0.winding);
    for tags in [
        &[LINE][..],
        &[MOVE, DATA],
        &[MOVE, CURVE, DATA],
        &[MOVE, CURVE, LINE, LINE],
        &[MOVE, 7],
    ] {
        let elements = tags
            .iter()
            .map(|&kind| Element {
                point: pt(1., 2.),
                kind,
            })
            .collect();
        assert!(Path::from_elements(elements, false).is_none());
    }
    assert!(
        Path::from_elements(
            vec![Element {
                point: pt(f64::NAN, 0.),
                kind: MOVE
            }],
            false
        )
        .is_none()
    );
    let mut path = decoded.clone();
    let first = decoded.length();
    path.line_to(pt(90., 90.));
    assert_ne!(path.encode(), decoded.encode());
    assert!(path.length() > first);
    assert_eq!(first, decoded.length());
    path.clear();
    assert_eq!(path.length(), 0.);
    assert_eq!(decoded.encode(), &encoded);
}

#[test]
fn sampling_selects_incoming_tangents_and_trimming_preserves_pen_lifts() {
    let path = svg("M4 2H14M2 10V20M50 60");
    assert_eq!(path.length(), 20.);
    let halfway = path.sample(0.5, true);
    assert_eq!(halfway.point, pt(14., 2.));
    assert_eq!(halfway.rotation, 0.);
    assert_eq!(path.sample(0.75, true).rotation, 90.);
    assert_eq!(path.sample(1., true).point, pt(2., 20.));
    assert_eq!(path.trim(0.5, 1.).encode(), svg("M2 10V20").encode());
    assert_eq!(
        path.trim(0.25, 0.75).encode(),
        svg("M9 2H14M2 10V15").encode()
    );
    assert_eq!(
        path.bounds(),
        Rect {
            x: 2.,
            y: 2.,
            width: 48.,
            height: 58.
        }
    );
    assert_eq!(svg("M2 3H0").sample(0., true).rotation, -180.);
    assert_eq!(svg("M3 4").sample(0.2, true).point, pt(3., 4.));
    assert_eq!(Path::default().sample(1., true).point, Point::default());
    let cusp = svg("M1 2C1 2 10 10 10 10");
    assert_eq!(cusp.sample(0., true).rotation, 0.);
    assert_eq!(cusp.sample(1., true).rotation, 0.);
}

#[test]
fn trim_wraps_percentages_and_preserves_complete_cycles() {
    use metrics::Trim;
    assert_eq!(
        Trim::new(25., 75., -0.5),
        Trim {
            start: 0.75,
            end: 0.25
        }
    );
    assert_eq!(Trim::new(1., 0., 2.25), Trim { start: 0., end: 1. });
    assert_eq!(Trim::new(0., 100., -0.4), Trim { start: 0., end: 1. });
    assert_eq!(Trim::new(0.4, 40., 0.5), Trim { start: 0., end: 0. });
    let mut path = svg("M0 0H100Z");
    path.edit().winding = true;
    assert!(path.trim(0., 0.5).0.winding);
    assert!(path.trim(0.5, 0.5).is_empty());
}

#[test]
fn label_gaps_follow_reveal_and_join_across_a_closed_seam() {
    let line = svg("M0 0 H100");
    let (cut, center) = line.label_gap(16., 12., 2.);
    assert_eq!(center, pt(50., 0.));
    near(cut.length(), 80.);
    let left = Rect {
        x: 20.,
        y: -5.,
        width: 20.,
        height: 10.,
    };
    let overlap = Rect { x: 35., ..left };
    let pieces = line.gaps(&[left, overlap], 0.8);
    near(pieces.length(), 45.);
    assert_eq!(pieces.contours().count(), 2);
    assert_eq!(pieces.current(), pt(80., 0.));
    let ring = svg("M0 0H100V100H0Z");
    let cut = ring.gaps(&[left], 1.);
    assert_eq!(cut.contours().count(), 1);
    near(cut.length(), 380.);
    assert_eq!(cut.elements()[0].point, pt(40., 0.));
    assert_eq!(cut.current(), pt(20., 0.));
    let top = Rect {
        x: 40.,
        y: 66.,
        width: 20.,
        height: 20.,
    };
    let curve = svg("M0 0C0 100 100 100 100 0");
    let clipped = curve.gaps(&[top], 1.);
    assert_eq!(clipped.contours().count(), 2);
    assert_eq!(
        clipped
            .elements()
            .iter()
            .filter(|e| e.kind == CURVE)
            .count(),
        2
    );
    near(clipped.elements()[3].point.x, 40.);
    near(clipped.elements()[4].point.x, 60.);
    assert_eq!(
        curve.gaps(&[Rect { y: 75., ..top }], 1.).encode(),
        curve.encode()
    );
}

#[test]
fn shapes_preserve_winding_start_points_and_independent_rounding() {
    let bounds = Rect {
        x: 0.,
        y: 0.,
        width: 120.,
        height: 60.,
    };
    let options = shapes::Shape {
        bounds,
        points: 5,
        radius: 12.,
        ..Default::default()
    };
    let rounded = options.path("Rectangle", "");
    assert_eq!(rounded.elements()[0].point, pt(0., 12.));
    assert_eq!(rounded.bounds(), bounds);
    let ellipse = options.path("Ellipse", "");
    assert_eq!(ellipse.elements()[0].point, pt(120., 30.));
    assert_eq!(ellipse.elements().len(), 13);
    assert_eq!(ellipse.bounds(), bounds);
    let polygon = options.path("Polygon", "");
    assert_eq!(polygon.elements().len(), 6);
    let star = shapes::Shape {
        inner_roundness: 40.,
        ..options
    }
    .path("Star", "");
    assert_eq!(
        star.elements().iter().filter(|e| e.kind == CURVE).count(),
        5
    );
    assert_eq!(star.elements()[0].point, pt(60., 0.));
    assert_eq!(star.current(), star.elements()[0].point);
    let mut rounded = svg("M0 0H120V60H0Z").round_corners(12.);
    assert_eq!(rounded.elements().len(), 17);
    rounded.line_to(pt(90., 0.));
    assert_eq!(rounded.contours().count(), 2);
}

#[test]
fn particle_groups_apply_child_then_parent_before_normalizing() {
    fn object<const N: usize>(entries: [(&str, Value); N]) -> Value {
        Value::Object(Arc::new(
            entries.into_iter().map(|(k, v)| (k.into(), v)).collect(),
        ))
    }
    let child = object([
        ("type", Value::String("Path".into())),
        (
            "props",
            object([
                ("data", svg("M0 0 H10").encode().clone()),
                ("x", Value::Number(8.)),
            ]),
        ),
    ]);
    let group = object([
        (
            "__layercake_type",
            Value::String("primitive-outline".into()),
        ),
        ("type", Value::String("Group".into())),
        (
            "props",
            object([
                ("rotation", Value::Number(90.)),
                ("scale", Value::Number(2.)),
            ]),
        ),
        ("children", Value::Array([child].into())),
    ]);
    let path = Path::particle_shape(&group).unwrap();
    assert_eq!(path.elements()[0].point, pt(0., 16.));
    assert_eq!(path.current(), pt(0., 36.));
    let mut points = [Point::default(); 72];
    assert!(path.particle_points(&mut points));
    near(points[0].y, -0.5 + 0.5 / 72.);
    near(points[71].y, 0.5 - 0.5 / 72.);
    assert!(points.iter().all(|p| p.x == 0.));
    assert!(!Path::default().particle_points(&mut points));
}

#[test]
fn connector_branches_clip_dashes_and_respect_the_budget() {
    let mut options = connectors::Connector {
        from: pt(10., 20.),
        to: pt(110., 20.),
        kind: "straight",
        animation: "dashes",
        direction: "center-out",
        progress: 1.,
        bend: 0.5,
        head_length: 12.,
        head_width: 10.,
        time: 0.5,
        period: 2.,
        size: 10.,
        spacing: 40.,
        dash: 16.,
        horizontal: true,
        start_head: true,
        end_head: true,
    };
    let mut shaft = Path::default();
    let mut arrow = Path::default();
    let mut flow = Path::default();
    assert!(options.build(&mut shaft, &mut arrow, &mut flow));
    near(shaft.length(), 100.);
    near(arrow.length(), 52.);
    near(flow.length(), 32.);
    assert_eq!(flow.contours().count(), 2);
    options.spacing = 1e-6;
    options.dash = 1e-6;
    assert!(!options.build(&mut shaft, &mut arrow, &mut flow));
}

#[test]
fn morph_matches_reordered_contours_and_aligns_winding_without_twisting() {
    use morph::{Color, Layer, Morph};
    let from = svg("M0 0H10V10H0Z M50 0H60V10H50Z");
    let to = svg("M60 10V0H50V10Z M0 10H10V0H0Z");
    let mut morph = Morph::default();
    let a = Layer {
        original: &from,
        region: &from,
        color: Color([1., 0., 0., 1.]),
    };
    let b = Layer {
        original: &to,
        region: &to,
        color: Color([0., 0., 1., 0.5]),
    };
    morph.add(Some(&a), Some(&b), 32).unwrap();
    let (mid, color) = morph.sample(0, 0.5).unwrap();
    assert_eq!(color, Color([0.5, 0., 0.5, 0.75]));
    near(mid.length(), 80.);
    assert_eq!(mid.contours().count(), 2);
    assert_eq!(mid.bounds(), from.bounds());
    assert_eq!(morph.sample(0, 1.).unwrap().0.encode(), to.encode());
    assert_eq!(morph.sample(0, -1.).unwrap().0.encode(), from.encode());
    assert_eq!(morph.sample(0, 0.5).unwrap().0.encode(), mid.encode());
}

#[test]
fn morph_keeps_exact_endpoints_and_collapses_missing_paint_at_its_center() {
    use morph::{Color, Layer, Morph};
    let mut ink = svg("M0 0C0 100 100 100 100 0Z");
    ink.edit().winding = true;
    let region = svg("M0 0L50 75L100 0Z");
    let a = Layer {
        original: &ink,
        region: &region,
        color: Color([0.5, 1., 0., 1.]),
    };
    let mut morph = Morph::default();
    morph.add(Some(&a), None, 96).unwrap();
    morph.add(None, Some(&a), 96).unwrap();
    let mut exact = morph.sample(0, 0.).unwrap().0;
    assert_eq!(exact.encode(), ink.encode());
    exact.clear();
    assert_eq!(morph.sample(0, 0.).unwrap().0.encode(), ink.encode());
    let (empty, transparent) = morph.sample(1, 0.).unwrap();
    assert!(empty.is_empty());
    assert_eq!(transparent, Color([0.5, 1., 0., 0.]));
    let (mid, color) = morph.sample(1, 0.5).unwrap();
    assert_eq!(color.0[3], 0.5);
    assert_eq!(mid.elements()[0].point, pt(25., 18.75));
    let reverse = morph.sample(0, 0.5).unwrap().0;
    assert_eq!(mid.elements().len(), reverse.elements().len());
    for (a, b) in mid.elements().iter().zip(reverse.elements()) {
        assert_eq!(a.kind, b.kind);
        assert!(a.point.near(b.point));
    }
    assert!(morph.sample(2, 0.5).is_none());
    assert!(morph.sample(0, f64::NAN).is_none());
    assert!(morph.add(Some(&a), None, 513).is_err());
    assert!(ink.check_morph().is_ok());
    assert!(svg("M1 2L4 5").check_morph().is_err());
    let many = svg(&"M0 0H1V1Z".repeat(257));
    let layer = Layer {
        original: &many,
        region: &many,
        color: a.color,
    };
    assert!(morph.add(Some(&layer), None, 16).is_err());
}

#[test]
fn almost_quadratic_bounds_do_not_lose_the_small_derivative_root() {
    let curve = svg(
        "M-490.6666666666667 0 C-576.2222222222223 0 -537.5555555555555 0 -374.6666666666667 0",
    );
    near(curve.bounds().x, -534.8601669648182);
}

#[test]
fn decimal_scan_agrees_with_the_standard_parser_at_digit_boundaries() {
    for token in [
        "0",
        "-0.0001",
        "123",
        "-.3125",
        "12.",
        "123456789012345",
        "9007199254740991",
        "6.02214076E23",
        "2.4e-6",
        "0.00000000000000000001",
        "+1.234567890123456789",
    ] {
        let path = svg(&format!("M{token} 1"));
        assert_eq!(path.current().x, token.parse::<f64>().unwrap(), "{token}");
    }
    for i in 1..300 {
        let number = format!("{}.{}", i * 193, i * 739);
        assert_eq!(
            svg(&format!("M1,{number}")).current().y,
            number.parse::<f64>().unwrap()
        );
    }
}

#[test]
fn closing_then_drawing_begins_a_distinct_contour() {
    let path = svg("M0 0 L1 2 Z L3 4");
    assert_eq!(path.contours().count(), 2);
    assert_eq!(
        path.elements()[3],
        Element {
            kind: MOVE,
            point: Point::default()
        }
    );
    let mut copy = path.clone();
    let original = path.bounds();
    copy.clear();
    copy.polyline(&[pt(5., 5.), pt(5., 5.), pt(9., 8.)], false);
    assert_eq!(copy.elements().len(), 2);
    assert_eq!(copy.length(), 5.);
    assert_eq!(copy.bounds().x, 5.);
    assert_eq!(path.bounds(), original);
}
