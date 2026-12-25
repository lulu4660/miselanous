"""Écrit shaders/tous.tscn : la liste de tous les ombreurs du jeu.

Le jeu les charge un par un depuis ses scripts ; à l'export, Godot ne prépare d'avance (« shader baker ») que ceux
qu'une scène montre. Cette scène n'est jamais ouverte : elle sert à ce que tout soit prêt dans l'application, au lieu
d'être calculé par le téléphone à la première ouverture. À relancer quand on ajoute un ombreur (complet.sh le vérifie).
"""
from pathlib import Path

JEU = Path(__file__).resolve().parent.parent
tous = sorted(p.relative_to(JEU).as_posix() for p in (JEU / "shaders").rglob("*.gdshader"))
o = ["[gd_scene format=3]", ""]
for i, p in enumerate(tous):
    o.append(f'[ext_resource type="Shader" path="res://{p}" id="{i}"]')
o.append("")
for i, p in enumerate(tous):
    o += [f'[sub_resource type="ShaderMaterial" id="m{i}"]', f'shader = ExtResource("{i}")', ""]
o += ['[node name="Tous" type="Node3D"]', ""]
for i, p in enumerate(tous):
    plat = "shader_type canvas_item" in (JEU / p).read_text()
    nom = Path(p).with_suffix("").as_posix().replace("shaders/", "").replace("/", "_")
    genre, ou = ("ColorRect", "material") if plat else ("MeshInstance3D", "material_override")
    o += [f'[node name="{nom}" type="{genre}" parent="."]', f'{ou} = SubResource("m{i}")', ""]
texte = "\n".join(o)
f = JEU / "shaders/tous.tscn"
if not f.exists() or f.read_text() != texte:
    f.write_text(texte)
print(len(tous), "ombreurs")
