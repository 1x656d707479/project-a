pub type Rect = (usize, usize, usize, usize);

const STEP: u8 = 6;
const MIN_WIDE: usize = 24;
const MIN_TALL: usize = 16;
const GAP: usize = 2;
const ENDS: usize = 6;
const CORNER: usize = 14;
const SEGMENTS: usize = 6000;
const PER_TOP: usize = 6;
const TRIES: usize = 200_000;
const LIMIT: usize = 600;

#[derive(Clone, Copy)]
struct Segment {
    y: usize,
    x1: usize,
    x2: usize,
}

fn horizontal(gray: &[u8], width: usize, height: usize) -> Vec<Segment> {
    let mut found = vec![Segment {
        y: 0,
        x1: 0,
        x2: width,
    }];
    for y in 1..height {
        let row = &gray[y * width..(y + 1) * width];
        let above = &gray[(y - 1) * width..y * width];
        let mut start = None;
        let mut last = 0;
        for x in 0..=width {
            let edge = x < width && row[x].abs_diff(above[x]) > STEP;
            if edge {
                if start.is_none() {
                    start = Some(x);
                }
                last = x;
            } else if let Some(first) = start {
                if x >= width || x - last > GAP {
                    if last + 1 - first >= MIN_WIDE {
                        found.push(Segment {
                            y,
                            x1: first,
                            x2: last + 1,
                        });
                    }
                    start = None;
                }
            }
        }
    }
    found.push(Segment {
        y: height,
        x1: 0,
        x2: width,
    });
    if found.len() > SEGMENTS {
        found.sort_by_key(|s| std::cmp::Reverse(s.x2 - s.x1));
        found.truncate(SEGMENTS);
        found.sort_by_key(|s| (s.y, s.x1));
    }
    found
}

fn side(gray: &[u8], width: usize, columns: (usize, usize), rows: (usize, usize)) -> Option<usize> {
    let inset = ((rows.1 - rows.0) / 5).min(CORNER);
    let from = rows.0 + inset;
    let to = rows.1 - inset;
    if to <= from {
        return None;
    }
    let need = (to - from) * 7 / 10;
    let mut best: Option<(usize, usize)> = None;
    for x in columns.0..=columns.1 {
        let hits = if x == 0 || x == width {
            to - from
        } else {
            (from..to)
                .filter(|y| gray[y * width + x].abs_diff(gray[y * width + x - 1]) > STEP)
                .count()
        };
        if hits >= need && best.is_none_or(|(_, most)| hits > most) {
            best = Some((x, hits));
        }
    }
    best.map(|(x, _)| x)
}

fn near(a: &Rect, b: &Rect) -> bool {
    a.0.abs_diff(b.0) <= ENDS
        && a.1.abs_diff(b.1) <= ENDS
        && (a.0 + a.2).abs_diff(b.0 + b.2) <= ENDS
        && (a.1 + a.3).abs_diff(b.1 + b.3) <= ENDS
}

pub fn detect(gray: &[u8], width: usize, height: usize) -> Vec<Rect> {
    if width < MIN_WIDE || height < MIN_TALL || gray.len() < width * height {
        return Vec::new();
    }
    let segments = horizontal(gray, width, height);
    let mut buckets: Vec<Vec<usize>> = vec![Vec::new(); width / ENDS + 2];
    for (i, s) in segments.iter().enumerate() {
        buckets[s.x1 / ENDS].push(i);
    }
    let mut found: Vec<Rect> = Vec::new();
    let mut tried = 0;
    for top in &segments {
        if found.len() >= LIMIT || tried >= TRIES {
            break;
        }
        let key = top.x1 / ENDS;
        let mut below: Vec<&Segment> = (key.saturating_sub(1)..=(key + 1).min(buckets.len() - 1))
            .flat_map(|k| buckets[k].iter().map(|i| &segments[*i]))
            .filter(|s| {
                s.y >= top.y + MIN_TALL
                    && s.x1.abs_diff(top.x1) <= ENDS
                    && s.x2.abs_diff(top.x2) <= ENDS
            })
            .collect();
        below.sort_by_key(|s| s.y);
        let mut taken = 0;
        for bottom in below {
            if taken >= PER_TOP || tried >= TRIES {
                break;
            }
            tried += 1;
            let rows = (top.y, bottom.y);
            let outer_left = top.x1.min(bottom.x1);
            let outer_right = top.x2.max(bottom.x2);
            let Some(left) = side(
                gray,
                width,
                (outer_left.saturating_sub(CORNER), outer_left + 2),
                rows,
            ) else {
                continue;
            };
            let Some(right) = side(
                gray,
                width,
                (
                    outer_right.saturating_sub(2),
                    (outer_right + CORNER).min(width),
                ),
                rows,
            ) else {
                continue;
            };
            if right < left + MIN_WIDE {
                continue;
            }
            let rect = (left, top.y, right - left, bottom.y - top.y);
            if rect.2 == width && rect.3 == height {
                continue;
            }
            if !found.iter().any(|other| near(other, &rect)) {
                found.push(rect);
                taken += 1;
            }
        }
    }
    found.truncate(LIMIT);
    found
}
