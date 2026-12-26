mod common;

use common::{pa, scratch};
use pa::screenshot::{cut_filter, png_size, reserve};
use pa::shot_elements::detect;

fn fill(gray: &mut [u8], width: usize, rect: (usize, usize, usize, usize), value: u8) {
    for y in rect.1..rect.1 + rect.3 {
        gray[y * width + rect.0..y * width + rect.0 + rect.2].fill(value);
    }
}

fn holds(found: &[(usize, usize, usize, usize)], want: (usize, usize, usize, usize)) -> bool {
    found.iter().any(|r| {
        r.0.abs_diff(want.0) <= 2
            && r.1.abs_diff(want.1) <= 2
            && r.2.abs_diff(want.2) <= 3
            && r.3.abs_diff(want.3) <= 3
    })
}

#[test]
fn elements_nested_and_overlapping_panels_are_found() {
    let (width, height) = (800, 600);
    let mut gray = vec![20u8; width * height];
    fill(&mut gray, width, (50, 40, 500, 400), 60);
    fill(&mut gray, width, (80, 90, 200, 120), 120);
    fill(&mut gray, width, (100, 110, 90, 40), 200);
    fill(&mut gray, width, (450, 300, 300, 220), 160);
    let found = detect(&gray, width, height);
    assert!(holds(&found, (80, 90, 200, 120)), "{found:?}");
    assert!(holds(&found, (100, 110, 90, 40)), "{found:?}");
    assert!(holds(&found, (450, 300, 300, 220)), "{found:?}");
    assert!(found.len() <= 600);
}

#[test]
fn elements_rounded_corners_and_empty_pictures() {
    let (width, height) = (400, 300);
    let mut gray = vec![10u8; width * height];
    fill(&mut gray, width, (60, 50, 200, 100), 180);
    for dy in 0..8usize {
        for dx in 0..8 - dy {
            for (x, y) in [
                (60 + dx, 50 + dy),
                (259 - dx, 50 + dy),
                (60 + dx, 149 - dy),
                (259 - dx, 149 - dy),
            ] {
                gray[y * width + x] = 10;
            }
        }
    }
    assert!(holds(&detect(&gray, width, height), (60, 50, 200, 100)));
    assert!(detect(&vec![40u8; width * height], width, height).is_empty());
    assert!(detect(&[0u8; 10], width, height).is_empty());
}

#[test]
fn cut_filters_and_reserved_names() {
    assert_eq!(cut_filter((100, 80), true, 0, 100), None);
    assert_eq!(cut_filter((100, 80), true, 30, 30), None);
    assert_eq!(
        cut_filter((100, 80), true, 0, 30).as_deref(),
        Some("crop=70:ih:30:0")
    );
    assert_eq!(
        cut_filter((100, 80), false, 50, 200).as_deref(),
        Some("crop=iw:50:0:0")
    );
    assert!(cut_filter((100, 80), false, 10, 20)
        .unwrap()
        .ends_with("vstack"));
    let dir = scratch("reserve");
    let target = format!("{}/a.png", dir.display());
    assert_eq!(reserve(&target).unwrap(), target);
    assert_eq!(
        reserve(&target).unwrap(),
        format!("{}/a-2.png", dir.display())
    );
    std::fs::write(dir.join("text.png"), "not a picture at all, no header").unwrap();
    assert_eq!(png_size(&dir.join("text.png")), None);
    let done = pa(&["screenshot", "cut", "x", "y", "sideways", "1", "2"], "");
    assert_eq!((done.code, done.out.as_str()), (2, ""));
}
