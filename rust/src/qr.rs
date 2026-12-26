use crate::json::Value;

const EC_PER_BLOCK: [usize; 11] = [0, 10, 16, 26, 18, 24, 16, 18, 22, 22, 26];
const BLOCKS: [usize; 11] = [0, 1, 1, 1, 2, 2, 4, 4, 4, 5, 5];
const MAX_VERSION: usize = 10;

fn raw_modules(ver: usize) -> usize {
    let mut result = (16 * ver + 128) * ver + 64;
    if ver >= 2 {
        let align = ver / 7 + 2;
        result -= (25 * align - 10) * align - 55;
        if ver >= 7 {
            result -= 36;
        }
    }
    result
}

fn data_codewords(ver: usize) -> usize {
    raw_modules(ver) / 8 - EC_PER_BLOCK[ver] * BLOCKS[ver]
}

fn gf_multiply(x: u32, y: u32) -> u32 {
    let mut z = 0u32;
    for i in (0..8).rev() {
        z = (z << 1) ^ ((z >> 7) * 0x11D);
        z ^= ((y >> i) & 1) * x;
    }
    z
}

fn divisor(degree: usize) -> Vec<u32> {
    let mut result = vec![0u32; degree - 1];
    result.push(1);
    let mut root = 1u32;
    for _ in 0..degree {
        for j in 0..result.len() {
            result[j] = gf_multiply(result[j], root);
            if j + 1 < result.len() {
                result[j] ^= result[j + 1];
            }
        }
        root = gf_multiply(root, 2);
    }
    result
}

fn remainder(data: &[u32], div: &[u32]) -> Vec<u32> {
    let mut result = vec![0u32; div.len()];
    for b in data {
        let factor = b ^ result.remove(0);
        result.push(0);
        for (i, coef) in div.iter().enumerate() {
            result[i] ^= gf_multiply(*coef, factor);
        }
    }
    result
}

fn put(bits: &mut Vec<u8>, value: u32, len: usize) {
    for i in (0..len).rev() {
        bits.push(((value >> i) & 1) as u8);
    }
}

fn bit(x: u32, i: usize) -> bool {
    (x >> i) & 1 != 0
}

fn align_positions(ver: usize, size: usize) -> Vec<usize> {
    if ver == 1 {
        return Vec::new();
    }
    let count = ver / 7 + 2;
    let step = (ver * 4 + count * 2 + 1).div_ceil(count * 2 - 2) * 2;
    let mut result = vec![6usize];
    let mut pos = size - 7;
    while result.len() < count {
        result.insert(1, pos);
        pos -= step;
    }
    result
}

fn patterns(history: &[i64; 7]) -> i64 {
    let n = history[1];
    let core =
        n > 0 && history[2] == n && history[3] == n * 3 && history[4] == n && history[5] == n;
    i64::from(core && history[0] >= n * 4 && history[6] >= n)
        + i64::from(core && history[6] >= n * 4 && history[0] >= n)
}

fn add_run(history: &mut [i64; 7], len: i64) {
    for i in (1..7).rev() {
        history[i] = history[i - 1];
    }
    history[0] = len;
}

#[allow(clippy::needless_range_loop)]
fn penalty(m: &[Vec<bool>], size: usize) -> i64 {
    let mut total = 0i64;
    let n = size as i64;
    for pass in 0..2 {
        for a in 0..size {
            let at = |b: usize| if pass == 0 { m[a][b] } else { m[b][a] };
            let mut run = 1i64;
            let mut history = [0i64; 7];
            let mut color = false;
            for b in 0..size {
                if at(b) == color {
                    run += 1;
                    if run == 5 {
                        total += 3;
                    } else if run > 5 {
                        total += 1;
                    }
                } else {
                    if history[0] == 0 {
                        run += n;
                    }
                    add_run(&mut history, run);
                    if !color {
                        total += patterns(&history) * 40;
                    }
                    color = at(b);
                    run = 1;
                }
            }
            if color {
                add_run(&mut history, run);
                run = 0;
            }
            run += n;
            add_run(&mut history, run);
            total += patterns(&history) * 40;
        }
    }
    for y in 0..size - 1 {
        for x in 0..size - 1 {
            let c = m[y][x];
            if c == m[y][x + 1] && c == m[y + 1][x] && c == m[y + 1][x + 1] {
                total += 3;
            }
        }
    }
    let dark = m.iter().flatten().filter(|c| **c).count() as i64;
    let all = n * n;
    let spread = (dark * 20 - all * 10).abs();
    total += ((spread + all - 1) / all - 1) * 10;
    total
}

struct Grid {
    size: usize,
    modules: Vec<Vec<bool>>,
    fixed: Vec<Vec<bool>>,
}

impl Grid {
    fn set_fn(&mut self, x: i64, y: i64, dark: bool) {
        self.modules[y as usize][x as usize] = dark;
        self.fixed[y as usize][x as usize] = true;
    }

    fn format_bits(&mut self, mask: u32) {
        let size = self.size as i64;
        let mut rem = mask;
        for _ in 0..10 {
            rem = (rem << 1) ^ ((rem >> 9) * 0x537);
        }
        let b = ((mask << 10) | rem) ^ 0x5412;
        for i in 0..=5 {
            self.set_fn(8, i, bit(b, i as usize));
        }
        self.set_fn(8, 7, bit(b, 6));
        self.set_fn(8, 8, bit(b, 7));
        self.set_fn(7, 8, bit(b, 8));
        for i in 9..15 {
            self.set_fn(14 - i, 8, bit(b, i as usize));
        }
        for i in 0..8 {
            self.set_fn(size - 1 - i, 8, bit(b, i as usize));
        }
        for i in 8..15 {
            self.set_fn(8, size - 15 + i, bit(b, i as usize));
        }
        self.set_fn(8, size - 8, true);
    }

    fn finder(&mut self, cx: i64, cy: i64) {
        let size = self.size as i64;
        for dy in -4i64..=4 {
            for dx in -4i64..=4 {
                let dist = dx.abs().max(dy.abs());
                let (xx, yy) = (cx + dx, cy + dy);
                if xx >= 0 && xx < size && yy >= 0 && yy < size {
                    self.set_fn(xx, yy, dist != 2 && dist != 4);
                }
            }
        }
    }

    fn apply_mask(&mut self, m: u32) {
        for y in 0..self.size {
            for x in 0..self.size {
                let invert = match m {
                    0 => (x + y) % 2 == 0,
                    1 => y % 2 == 0,
                    2 => x % 3 == 0,
                    3 => (x + y) % 3 == 0,
                    4 => (x / 3 + y / 2) % 2 == 0,
                    5 => x * y % 2 + x * y % 3 == 0,
                    6 => (x * y % 2 + x * y % 3) % 2 == 0,
                    _ => ((x + y) % 2 + x * y % 3) % 2 == 0,
                };
                if invert && !self.fixed[y][x] {
                    self.modules[y][x] = !self.modules[y][x];
                }
            }
        }
    }
}

pub fn encode(text: &str) -> Option<(usize, u32, Vec<Vec<bool>>)> {
    let bytes = text.as_bytes();
    let ver = (1..=MAX_VERSION).find(|v| {
        let count_bits = if *v < 10 { 8 } else { 16 };
        4 + count_bits + bytes.len() * 8 <= data_codewords(*v) * 8
    })?;
    let size = ver * 4 + 17;
    let mut bits: Vec<u8> = Vec::new();
    put(&mut bits, 4, 4);
    put(&mut bits, bytes.len() as u32, if ver < 10 { 8 } else { 16 });
    for b in bytes {
        put(&mut bits, u32::from(*b), 8);
    }
    let capacity = data_codewords(ver) * 8;
    let head = 4.min(capacity - bits.len());
    put(&mut bits, 0, head);
    let fill = (8 - bits.len() % 8) % 8;
    put(&mut bits, 0, fill);
    let mut pad = 0xECu32;
    while bits.len() < capacity {
        put(&mut bits, pad, 8);
        pad ^= 0xEC ^ 0x11;
    }
    let data: Vec<u32> = bits
        .chunks(8)
        .map(|c| c.iter().fold(0u32, |v, b| (v << 1) | u32::from(*b)))
        .collect();

    let blocks = BLOCKS[ver];
    let ec_len = EC_PER_BLOCK[ver];
    let raw = raw_modules(ver) / 8;
    let short_blocks = blocks - raw % blocks;
    let short_len = raw / blocks;
    let div = divisor(ec_len);
    let mut split: Vec<Vec<u32>> = Vec::new();
    let mut k = 0;
    for i in 0..blocks {
        let len = short_len - ec_len + usize::from(i >= short_blocks);
        let mut chunk = data[k..k + len].to_vec();
        k += len;
        let ec = remainder(&chunk, &div);
        if i < short_blocks {
            chunk.push(0);
        }
        chunk.extend(ec);
        split.push(chunk);
    }
    let mut all: Vec<u32> = Vec::new();
    for i in 0..split[0].len() {
        for (j, block) in split.iter().enumerate() {
            if i != short_len - ec_len || j >= short_blocks {
                all.push(block[i]);
            }
        }
    }

    let mut grid = Grid {
        size,
        modules: vec![vec![false; size]; size],
        fixed: vec![vec![false; size]; size],
    };
    for i in 0..size as i64 {
        grid.set_fn(6, i, i % 2 == 0);
        grid.set_fn(i, 6, i % 2 == 0);
    }
    let s = size as i64;
    grid.finder(3, 3);
    grid.finder(s - 4, 3);
    grid.finder(3, s - 4);
    let pos = align_positions(ver, size);
    for (i, px) in pos.iter().enumerate() {
        for (j, py) in pos.iter().enumerate() {
            if (i == 0 && j == 0)
                || (i == 0 && j == pos.len() - 1)
                || (i == pos.len() - 1 && j == 0)
            {
                continue;
            }
            for dy in -2i64..=2 {
                for dx in -2i64..=2 {
                    grid.set_fn(
                        *px as i64 + dx,
                        *py as i64 + dy,
                        dx.abs().max(dy.abs()) != 1,
                    );
                }
            }
        }
    }
    grid.format_bits(0);
    if ver >= 7 {
        let mut rem = ver as u32;
        for _ in 0..12 {
            rem = (rem << 1) ^ ((rem >> 11) * 0x1F25);
        }
        let b = ((ver as u32) << 12) | rem;
        for i in 0..18i64 {
            let a = s - 11 + i % 3;
            let c = i / 3;
            grid.set_fn(a, c, bit(b, i as usize));
            grid.set_fn(c, a, bit(b, i as usize));
        }
    }

    let mut k = 0usize;
    let mut right = size as i64 - 1;
    while right >= 1 {
        if right == 6 {
            right = 5;
        }
        for vert in 0..size as i64 {
            for j in 0..2 {
                let x = (right - j) as usize;
                let upward = ((right + 1) & 2) == 0;
                let y = if upward { s - 1 - vert } else { vert } as usize;
                if !grid.fixed[y][x] && k < all.len() * 8 {
                    grid.modules[y][x] = bit(all[k >> 3], 7 - (k & 7));
                    k += 1;
                }
            }
        }
        right -= 2;
    }

    let mut best = 0u32;
    let mut best_score = i64::MAX;
    for m in 0..8u32 {
        grid.apply_mask(m);
        grid.format_bits(m);
        let score = penalty(&grid.modules, size);
        if score < best_score {
            best = m;
            best_score = score;
        }
        grid.apply_mask(m);
    }
    grid.apply_mask(best);
    grid.format_bits(best);
    Some((ver, best, grid.modules))
}

pub fn call(args: &[Value]) -> Value {
    let Some(text) = args.first().and_then(Value::text) else {
        return Value::Null;
    };
    match encode(text) {
        None => Value::Null,
        Some((ver, mask, modules)) => {
            let rows = modules
                .iter()
                .map(|r| Value::Text(r.iter().map(|c| if *c { '1' } else { '0' }).collect()))
                .collect();
            Value::Map(vec![
                ("size".into(), Value::Int((ver * 4 + 17) as i64)),
                ("version".into(), Value::Int(ver as i64)),
                ("mask".into(), Value::Int(i64::from(mask))),
                ("modules".into(), Value::List(rows)),
            ])
        }
    }
}
