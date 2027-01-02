//! Des maillages tirés de fonctions de distance.
//!
//! `Shape` vient presque tel quel de `examples/dressed_mannequin.rs` de symplect3d v0.6.1,
//! licence MIT, Copyright (c) 2026 tuzumi minami.

use std::collections::BTreeMap;

use symplect3d::glam::Vec3;

#[derive(Clone, Default)]
pub struct Shape {
    pub positions: Vec<Vec3>,
    pub triangles: Vec<[u32; 3]>,
}

impl Shape {
    /// The surface where `distance` is zero, without the part where `opening` is positive.
    /// One vertex per cell of a grid that the surface crosses, joined across the crossed
    /// edges of the grid ("surface nets"), and then moved for even triangles.
    pub fn new(
        distance: impl Fn(Vec3) -> f32,
        opening: impl Fn(Vec3) -> f32,
        [low, high]: [Vec3; 2],
        cell: f32,
    ) -> Self {
        let counts = ((high - low) / cell)
            .to_array()
            .map(|n| n.ceil() as usize + 1);
        let at = |[x, y, z]: [usize; 3]| (z * counts[1] + y) * counts[0] + x;
        let place = |c: [usize; 3]| low + Vec3::from_array(c.map(|i| i as f32)) * cell;
        let mut grid = Vec::with_capacity(counts.iter().product());
        for z in 0..counts[2] {
            for y in 0..counts[1] {
                grid.extend((0..counts[0]).map(|x| distance(place([x, y, z]))));
            }
        }
        let mut shape = Self::default();
        let mut vertices = BTreeMap::new();
        let mut vertex = |shape: &mut Self, cell_at: [usize; 3]| {
            *vertices.entry(at(cell_at)).or_insert_with(|| {
                shape.positions.push(place(cell_at) + 0.5 * cell);
                shape.positions.len() as u32 - 1
            })
        };
        for z in 1..counts[2] - 1 {
            for y in 1..counts[1] - 1 {
                for x in 1..counts[0] - 1 {
                    let here = [x, y, z];
                    for axis in 0..3 {
                        let mut next = here;
                        next[axis] += 1;
                        let inside = grid[at(here)] < 0.0;
                        if inside == (grid[at(next)] < 0.0) {
                            continue;
                        }
                        // The four cells around this edge of the grid.
                        let (u, v) = ((axis + 1) % 3, (axis + 2) % 3);
                        let [a, b, c, d] = [[1, 1], [0, 1], [0, 0], [1, 0]].map(|[i, j]| {
                            let mut cell_at = here;
                            cell_at[u] -= i;
                            cell_at[v] -= j;
                            vertex(&mut shape, cell_at)
                        });
                        let [b, d] = if inside { [b, d] } else { [d, b] };
                        shape.triangles.extend([[a, b, c], [a, c, d]]);
                    }
                }
            }
        }
        for p in &mut shape.positions {
            *p = onto(*p, &distance);
        }
        shape.cut(&opening);
        shape.even_out(&distance, &opening);
        shape
    }

    /// Edges with their triangles.
    fn edges(&self) -> BTreeMap<[u32; 2], Vec<usize>> {
        let mut edges = BTreeMap::<_, Vec<_>>::new();
        for (t, &[a, b, c]) in self.triangles.iter().enumerate() {
            for [a, b] in [[a, b], [b, c], [c, a]] {
                edges.entry([a.min(b), a.max(b)]).or_default().push(t);
            }
        }
        edges
    }

    fn cut(&mut self, opening: impl Fn(Vec3) -> f32) {
        let positions = std::mem::take(&mut self.positions);
        self.triangles.retain(|t| {
            let sum: Vec3 = t.iter().map(|&i| positions[i as usize]).sum();
            opening(sum / 3.0) < 0.0
        });
        // A triangle with two free edges would be flat once its corners lie on the border.
        loop {
            let mut free = vec![0; self.triangles.len()];
            for around in self.edges().values().filter(|t| t.len() == 1) {
                free[around[0]] += 1;
            }
            let count = self.triangles.len();
            let mut free = free.iter();
            self.triangles
                .retain(|_| free.next().is_some_and(|&n| n < 2));
            if self.triangles.len() == count {
                break;
            }
        }
        let mut names = vec![None; positions.len()];
        for i in self.triangles.iter_mut().flatten() {
            let old = *i as usize;
            *i = *names[old].get_or_insert_with(|| {
                self.positions.push(positions[old]);
                self.positions.len() as u32 - 1
            });
        }
    }

    /// Moves each vertex towards the mean of its neighbours, on the surface and the border.
    fn even_out(&mut self, distance: impl Fn(Vec3) -> f32, opening: impl Fn(Vec3) -> f32) {
        let mut around = vec![Vec::new(); self.positions.len()];
        let mut border = vec![Vec::new(); self.positions.len()];
        for ([a, b], triangles) in self.edges() {
            for (from, to) in [(a, b), (b, a)] {
                around[from as usize].push(to);
                if triangles.len() == 1 {
                    border[from as usize].push(to);
                }
            }
        }
        for _ in 0..20 {
            let old = self.positions.clone();
            for (i, p) in self.positions.iter_mut().enumerate() {
                let on_border = !border[i].is_empty();
                let near = if on_border { &border[i] } else { &around[i] };
                let sum: Vec3 = near.iter().map(|&j| old[j as usize]).sum();
                *p = onto(p.lerp(sum / near.len() as f32, 0.5), &distance);
                for _ in 0..if on_border { 4 } else { 0 } {
                    *p = onto(onto(*p, &opening), &distance);
                }
            }
        }
    }

    pub fn normals(&self) -> Vec<Vec3> {
        let mut normals = vec![Vec3::ZERO; self.positions.len()];
        for t in &self.triangles {
            let [a, b, c] = t.map(|i| self.positions[i as usize]);
            let normal = (b - a).cross(c - a);
            t.iter().for_each(|&i| normals[i as usize] += normal);
        }
        normals
    }
}

/// A point near `p` where `distance` is zero.
fn onto(mut p: Vec3, distance: &impl Fn(Vec3) -> f32) -> Vec3 {
    const STEP: f32 = 1e-3;
    for _ in 0..4 {
        let slope =
            Vec3::from_array([Vec3::X, Vec3::Y, Vec3::Z].map(|axis| {
                (distance(p + axis * STEP) - distance(p - axis * STEP)) / (2.0 * STEP)
            }));
        p -= slope * (distance(p) / slope.length_squared().max(1e-6));
    }
    p
}
