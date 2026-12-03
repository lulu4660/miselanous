use hp_sim::world::World;
use serde_json::Value;
#[test]
fn dbg() {
    let g: Value = serde_json::from_str(&std::fs::read_to_string("../golden/world/seed11.json").unwrap()).unwrap();
    let w = World::new(11);
    let chk = |key: &str, grid: Vec<f64>| {
        let st = g[key]["stride"].as_u64().unwrap() as usize;
        let vals: Vec<f64> = g[key]["values"].as_array().unwrap().iter().map(|x| x.as_f64().unwrap()).collect();
        let mut bad = 0; let mut first = None; let mut worst = 0f64;
        for (n, want) in vals.iter().enumerate() {
            let d = (grid[n * st] - want).abs();
            if d > 1e-4 { bad += 1; if first.is_none() { first = Some((n * st, grid[n*st], *want)); } }
            worst = worst.max(d);
        }
        println!("{key}: bad {bad}/{} worst {worst:.3e} first {first:?}", vals.len());
    };
    chk("heights", w.heights.iter().map(|&x| x as f64).collect());
    chk("roadDist", w.road_dist.iter().map(|&x| x as f64).collect());
    chk("roadType", w.road_type.iter().map(|&x| x as f64).collect());
    chk("biome", w.biome.iter().map(|&x| x as f64).collect());
    chk("ground", w.ground.iter().map(|&x| x as f64).collect());
    chk("roadIdx", w.road_idx.iter().map(|&x| x as f64).collect());
    println!("lake {:?} js {}", w.lake, g["lake"]);
    for (r, gr) in w.roads.iter().zip(g["roads"].as_array().unwrap()) {
        println!("{} {} js {}", r.name, r.pts.len(), gr["count"]);
        let p = &gr["pts"].as_array().unwrap()[3]; let i = p[0].as_u64().unwrap() as usize;
        println!("  pt{i} rs x {} z {} y {} | js {:?}", r.pts[i].x, r.pts[i].z, r.pts[i].y, p);
    }
}
