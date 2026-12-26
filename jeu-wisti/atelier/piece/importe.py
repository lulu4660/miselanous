# Les images des heures s'importent comme celles de la fin d'après-midi : mêmes réglages, sans avoir à ouvrir l'éditeur.
import re,sys; from pathlib import Path; D=Path(__file__).resolve().parents[2]/"decor"
for f in sorted((D/"heures").glob("*.*"))+sorted((D/"quartier"/"heures").glob("*.*")):
    if f.suffix not in(".png",".jpg") or f.with_name(f.name+".import").exists(): continue
    m=D/"quartier"/("zones.png" if "lampes" in f.name else "ciel.jpg") if "quartier" in f.parts else D/(re.sub(r"_(matin|jour|soir|nuit|noire)$","",f.stem)+f.suffix)
    p=m.with_name(m.name+".import").read_text().split("[params]")[1]
    f.with_name(f.name+".import").write_text('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="res://%s"\n\n[params]%s'%(f.relative_to(D.parent),p)); print("import",f.name,"comme",m.name)
