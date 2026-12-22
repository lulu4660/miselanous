# Meubles, plantes et matières du salon : Poly Haven, licence CC0 (libres, même dans un jeu vendu). Rangés dans atelier/out/ph.
import json,os,urllib.request as R; from concurrent.futures import ThreadPoolExecutor
S=os.path.dirname(os.path.abspath(__file__))+"/../out/ph/"; H={"User-Agent":"Mozilla/5.0 (compatible; asset-fetch)"}
MODELES=["potted_plant_01","potted_plant_02","modern_wooden_cabinet","ceramic_vase_01","ceramic_vase_04","mid_century_lounge_chair","wicker_basket_02","side_table_01","hanging_picture_frame_01"]; MATIERES={"herringbone_parquet":"2k","painted_plaster_wall":"1k","rough_linen":"1k"}; CIELS={"studio_garden":"2k"}
def lit(u): return R.urlopen(R.Request(u,headers=H),timeout=60).read()
def prend(a):
    u,p=a; p=os.path.normpath(S+p); assert p.startswith(os.path.normpath(S)+os.sep) and u.startswith("https://dl.polyhaven.org/")
    if not os.path.exists(p): os.makedirs(os.path.dirname(p),exist_ok=True); d=lit(u); open(p,"wb").write(d)
    return os.path.getsize(p)
L=[]
for m in MODELES: g=json.loads(lit("https://api.polyhaven.com/files/"+m))["gltf"]["1k"]["gltf"]; L+=[(g["url"],f"{m}/{m}.gltf")]+[(x["url"],f"{m}/{k}") for k,x in g["include"].items()]
for m,r in MATIERES.items():
    f=json.loads(lit("https://api.polyhaven.com/files/"+m))
    for c in("Diffuse","nor_gl","Rough"): L.append((f[c][r]["jpg"]["url"],f"{m}/{c}.jpg"))
for m,r in CIELS.items(): L.append((json.loads(lit("https://api.polyhaven.com/files/"+m))["hdri"][r]["hdr"]["url"],f"{m}.hdr"))
with ThreadPoolExecutor(8) as e: t=list(e.map(prend,L))
print(len(t),"fichiers",round(sum(t)/1e6,1),"Mo")
