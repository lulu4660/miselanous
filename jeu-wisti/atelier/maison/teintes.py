"""Les noms, les prix et les couleurs de base des papiers, des sols et des tapis -> maison/revetements.json (lu par le jeu)."""
import json,os,cv2,numpy as np
W=os.path.dirname(os.path.abspath(__file__))+"/"
SOLS={
 "chevrons":("Parquet à chevrons",0,["#DFA468","#BF7B45","#6E3F2A"],["#E9C79A","#CFA271","#8A6242"],["#8F5B3A","#6B4029","#3B2318"],["#D8CDBD","#BBAC98","#7E7263"]),
 "lames":("Parquet à lames",160,["#E3B27A","#C98B50","#7A4A2C"],["#EFD7B4","#D9B98C","#957350"],["#9A6844","#6F452C","#3A2217"],["#D9D2C6","#BDB3A4","#857B6E"],["#8FB3AE","#6D9691","#456763"]),
 "batons":("Parquet à bâtons rompus",240,["#D9995B","#B97643","#643824"],["#EBCFA6","#D1AC7D","#8D6B48"],["#7C4B32","#5B3524","#2F1C14"]),
 "mosaique":("Parquet mosaïque",220,["#D8A063","#B27242","#5F3825"],["#9A6A48","#744830","#3A241A"],["#E8D3B4","#CDB08A","#927653"]),
 "carreaux":("Grands carreaux",180,["#F1E6D3","#E2D3BC","#B9A88F"],["#CFE0DB","#B9D0CB","#8AA39E"],["#3F5C66","#365059","#22343B"],["#E9B9A2","#DDA58D","#A9745F"]),
 "damier":("Damier",260,["#F5EDDD","#33393F","#8B8379"],["#F6EBD5","#3E8A85","#9C9584"],["#F7E9D7","#D9745A","#A58B78"],["#F3E8CF","#E3AF3F","#A8946A"],["#F4EAF0","#C9A3C4","#A08C9C"]),
 "petits_carreaux":("Petits carreaux",190,["#F4EEE2","#6FB3AE","#BDB3A4"],["#F6E9DD","#E58F77","#BFA799"],["#DDE8EE","#4C79A8","#9FB0BC"],["#F6EBCB","#EAB440","#C0AE84"]),
 "hexagones":("Hexagones",230,["#F3EADA","#D9CBB4","#A99B86"],["#E8F0EA","#76AE94","#9DB3A6"],["#F4DDD0","#D97F66","#B08E80"],["#454B55","#6C7683","#23272E"]),
 "tomettes":("Tomettes",200,["#C96F4A","#A94F35","#5E3427"],["#D98E63","#BE6D48","#6E4634"],["#8E4A3C","#6E342B","#3A1F1B"]),
 "ciment_etoile":("Carreaux de ciment étoile",320,["#F3EAD9","#2F6E78","#E0A53B","#C9604A"],["#EFE6DE","#5B6C8F","#D98C7A","#2F3B57"],["#F2EBDC","#6E8F5E","#E3B75A","#3F5B3C"]),
 "ciment_arcs":("Carreaux de ciment vagues",300,["#F4EBDC","#D9775C","#EAB64F","#2F7F86"],["#EEF0E8","#7FA9A3","#33565C","#D9C7A0"],["#F6E8E2","#C77F93","#7E4A66","#EBC2B0"]),
 "ciment_fleur":("Carreaux de ciment fleur",310,["#F2E7D4","#E2A93F","#C2533F","#2E6F73"],["#F0E9E4","#8FB0C8","#E8927C","#3E5F86"],["#EFE8D6","#A9BE8B","#E6B457","#4F7352"]),
 "terrazzo":("Terrazzo",280,["#F3EBDF","#D98067","#6FA59E","#E3B152"],["#E9E4DE","#9B9186","#5E5A57","#C9B9A4"],["#F6E3DC","#C96A74","#7C8FB3","#EFC27B"],["#2F3B47","#E2B25A","#D98774","#7FB1AC"]),
 "pierre":("Dalles de pierre",240,["#D9CDB8","#BBAA90","#857862"],["#B9C0BE","#96A09F","#666F6E"],["#C9A98A","#A98262","#6C513D"]),
 "moquette":("Moquette",120,["#CFBFA6","#B7A488"],["#7FA9A3","#6A938D"],["#C9788A","#B26376"],["#5C6E96","#4C5C82"],["#9BAF7F","#86996B"],["#A08BB8","#8A76A1"]),
 "moquette_etoiles":("Moquette étoilée",190,["#3E4A78","#F0CF72","#F6EBD2"],["#5F4A78","#F2B8C6","#F6EBD2"],["#2F6B70","#F2D58A","#F5EFE0"]),
 "tatami":("Tatami",260,["#D9CF9C","#3F5A46"],["#CFC79B","#6B3F3A"],["#E0D8B0","#2E3B57"]),
 "beton":("Béton ciré",210,["#BDB8B0","#A7A199"],["#8E9596","#7C8485"],["#CDBBA8","#B9A590"],["#5D6468","#4E5559"]),
}
# ceux du jardin
SOLS|={
 "gazon":("Gazon",0,["#6FA046","#477F3A","#F3EFE0","#F0C94A"],["#92A848","#688637","#F3EFE0","#F0C94A"],["#5FA065","#3F7F58","#F3EFE0","#E9A3B8"],["#C9B85A","#A08E45","#F3EFE0","#E7A04A"]),
 "prairie":("Prairie fleurie",180,["#78A248","#4C7E3A","#FBF6EA","#E8553C"],["#9CB552","#6E9444","#8D9CE0","#F2C84A"],["#7FB160","#4F8A50","#F2A9C0","#FBF6EA"]),
 "trefle":("Trèfle",140,["#6FAF5A","#4C8E4A","#F7EFE4","#EFB9C8"],["#8DB85A","#639544","#EFB9C8","#F7EFE4"]),
 "mousse":("Mousse",160,["#92AE4C","#64883C"],["#7FA55E","#4F7D4A"],["#B3B057","#87883E"]),
 "gravier":("Gravier",150,["#E9DDC8","#CDBBA0","#A8957C"],["#DADCDA","#B4B9BA","#8C9394"],["#EBCFB4","#D0A88A","#9C7660"]),
 "galets":("Galets",190,["#D9D3C8","#AEB3B4","#8B8B8A","#C9A98A"],["#EDE6DA","#CFC5B4","#A99B88","#DDB9A0"],["#7E8A92","#5F6B74","#49535B","#9AA39F"]),
 "sable":("Sable",130,["#F0DDB4","#E0C48F"],["#F3E6D2","#E0CDB2"],["#E3B68C","#CC9668"]),
 "copeaux":("Copeaux d'écorce",120,["#B07A50","#8F5B3A","#C99A6C"],["#8A5A40","#6B4230","#A87A58"],["#C9A070","#A67C50","#E0C29A"]),
 "terre":("Terre",90,["#8A6246","#6E4B36","#A98A6C"],["#5E463A","#463229","#7F6A5A"],["#A8704C","#8A5538","#C49A78"]),
 "dalles_herbe":("Dalles et herbe",260,["#DCCFB8","#BDAD94","#6FA648","#4F8A3C"],["#BFC6C4","#9AA4A4","#7FA84C","#5A8A40"],["#D3A988","#B0866A","#86AE4E","#5F9040"]),
 "paves":("Pavés",230,["#C9BBA6","#A3937E","#7D6F5E"],["#A9B0B4","#868F95","#5F676D"],["#C48A6C","#A46A50","#6E4838"]),
 "terrasse":("Terrasse en bois",250,["#C99865","#A87546","#5E402A"],["#B9AFA2","#968B7E","#5A524A"],["#8F5E42","#70452F","#3A251A"],["#E0C39A","#C4A274","#80613F"]),
}
UNIS=[("Pêche","#EDB48C","#E3A27B"),("Crème","#F3E4C6","#EBD8B4"),("Blanc doux","#F4EFE6","#E9E2D5"),("Terre cuite","#D98A66","#CB7752"),("Moutarde","#E5B650","#D9A43B"),("Sauge","#B4C49A","#A3B587"),("Vert d'eau","#A9CFC4","#95C0B4"),("Sarcelle","#4F9296","#3F8086"),("Bleu ciel","#AFCDE2","#9BBDD6"),("Bleu nuit","#3D4F7A","#324268"),("Lavande","#C6B7DB","#B5A4CE"),("Rose thé","#E9BBB8","#DEA7A5"),("Framboise","#C4607A","#B24F69"),("Olive","#8C9160","#7B8050"),("Gris perle","#C9CBC9","#B9BCBA"),("Chocolat","#7E5A47","#6D4B3A"),("Anthracite","#4C5259","#40464C"),("Prune","#75507C","#65426C")]
PAPIERS={
 "uni":("Peinture",0,*[[a,b] for _,a,b in UNIS]),
 "rayures":("Rayures",60,["#F5E9D2","#E9C987"],["#F4EEE4","#A8C9BE"],["#F7E6DC","#E8A996"],["#E9EEF3","#8FB0CE"],["#F0E9F4","#C0A9D6"],["#4C6B72","#40595F"]),
 "rayures_fines":("Rayures de matelas",70,["#F6EEDD","#4C79A8","#4C79A8"],["#F6EEDD","#C9604A","#E3A33E"],["#EFF1E6","#6E8F5E","#B7C79B"],["#F5E9E4","#B26376","#E2A9B2"]),
 "pois":("Petits pois",60,["#F6E6C9","#DE6350"],["#A9CFC4","#F7F1E3"],["#E9BBB8","#FBF1E6"],["#3D4F7A","#F2D58A"],["#F4EFE6","#4C5259"],["#E5B650","#FBF3DF"]),
 "confettis":("Confettis",75,["#F6EBD5","#DE6350","#2F7F86","#EBB23C"],["#E7EEF0","#5B7FB0","#E89A86","#F0C766"],["#3F4C63","#F0C766","#E88F7E","#8FC3BA"]),
 "vichy":("Vichy",80,["#F8F1E4","#D9604F"],["#F6F3EA","#6B94C2"],["#F6F1E2","#8FB07C"],["#F8F0DC","#E6B244"],["#F8EDEE","#DB8FA0"]),
 "feuillage":("Feuillage",130,["#F4EAD6","#5F8F6B","#D9A24E","#2F6B62"],["#E9C3AA","#7D9B6A","#F5E3C4","#B4583F"],["#2E4A4C","#6FA58A","#E0B25C","#3F7268"],["#EAF0EA","#8FB3C4","#E0A9A0","#5C86A3"]),
 "jungle":("Jungle",160,["#F3E8CE","#3E7F5C","#7FAF6B","#235A4C"],["#1F4643","#3F8A6A","#8FBF77","#2E6B5C"],["#F6DDD0","#D9775C","#5F9A83","#9C4A3C"]),
 "fleurs":("Fleurs des champs",140,["#F7ECD8","#E07A66","#F0BE4A","#7FA073"],["#DCE9EC","#F6F1E6","#EBBB4E","#6F9FA6"],["#4B3F63","#D98FB0","#F0C766","#7FA08C"],["#F6E3E0","#C4607A","#F2C661","#93AD80"]),
 "marguerites":("Marguerites",110,["#8FBFB4","#FBF5E8","#F0BE4A"],["#E8B04A","#FBF5E8","#C9603F"],["#5F7FB0","#FBF5E8","#F2CB5E"],["#E9A793","#FBF5E8","#F0BE4A"]),
 "losanges":("Losanges",90,["#F1E3CB","#E3C79C","#FBF5E8"],["#7FAFA8","#6B9C95","#E8F0E6"],["#C97F8E","#B86C7C","#F6E2DD"],["#4C5F86","#41527A","#E6C978"]),
 "eventails":("Éventails",150,["#F4E9D3","#4F9296","#D9A441"],["#2F4A5E","#4C7486","#E6BE6A"],["#F8E8E0","#DE8A74","#C9973F"],["#2F5A50","#4F8672","#E9C678"]),
 "arcs":("Arcs-en-ciel",120,["#F6EDDD","#DE7A62","#EBB64C","#5FA39B"],["#E9E4F0","#8E7FC0","#E9A9B4","#6FA9C9"],["#F3E3D0","#B4583F","#D9A05E","#7C5A48"]),
 "nuages":("Nuages",120,["#A9CDE4","#F8F6F0","#E3EFF6"],["#F3C9BC","#FBF1E6","#F8DFD3"],["#4A5C86","#8295BD","#667AA6"]),
 "etoiles":("Nuit étoilée",130,["#34436E","#F4D77E","#F6EFDD"],["#F3E9D6","#E0AC45","#8FB0C8"],["#5A4777","#F2C9D6","#F4DE95"]),
 "chats":("Petits chats",150,["#F4E6CA","#3B3A44","#DE7A62","#4F9296"],["#A9CFC4","#2F3B45","#F7F1E3","#E3A33E"],["#E9BBB8","#4B3F4F","#FBF1E6","#7E5F86"],["#E5B650","#3B3A44","#FBF3DF","#B4583F"]),
 "minois":("Minois",150,["#F6EDDD","#3B3A44","#E3A35E"],["#CFE0D6","#4C5259","#F4EFE6"],["#F3D3C6","#B4583F","#7E5A47"]),
 "poissons":("Banc de poissons",140,["#E6F0EC","#4F9296","#E88F7E","#EBB64C"],["#2F6B78","#A9D3CC","#F0C766","#E9927E"],["#F6E8D4","#D9604F","#E6B244","#5F86B0"]),
 "vagues":("Grandes vagues",130,["#F6E9D0","#EBB64C","#DE7A62","#5FA39B"],["#E4EEF2","#A9CADD","#6E9DC0","#3F6690"],["#F8E6E0","#EDB8B0","#D98A8E","#A3607A"]),
 "collines":("Collines",190,["#F5E3C6","#C9D0A2","#93AF82","#5F8A6B"],["#F4D3BF","#D9A3A0","#A87B92","#6C5680"],["#CFE4EA","#A6C9C4","#6FA39B","#3F7478"]),
 "lambris":("Lambris",110,["#F4EEE0","#E9E0CC","#B7AA92"],["#D9A566","#BD8347","#734A2C"],["#A9C4B8","#96B3A6","#66837A"],["#5C7F92","#4D6E80","#2F4754"],["#8A5C40","#6F452E","#3A241A"]),
 "briques":("Briques",170,["#C9775A","#AD5A43","#D8C5AF"],["#F1E9DC","#E3D8C7","#C6B9A6"],["#8D5A4B","#6E4238","#B5A08E"],["#7F8B8C","#697576","#B9BFBC"]),
 "metro":("Carreaux métro",160,["#F7F4EC","#EDE8DC","#C2BBAC"],["#6FAFA6","#5E9E95","#D9E3DC"],["#2F5F63","#285357","#A9BDB8"],["#EBB64C","#DEA63A","#F3E6C6"],["#E6A79A","#DB9688","#F4E4DB"]),
 "zelliges":("Zelliges",220,["#5FA79F","#2F7F86","#E4EBE0"],["#F2EADB","#DCCFB8","#B8A98F"],["#4C79B0","#2F5688","#DDE6EA"],["#D98A5E","#B9613F","#EBDCC8"],["#7FA56B","#557F4C","#E4E8D3"]),
 "panneaux":("Boiserie",180,["#F3EFE6","#EDE7DA"],["#A9BFB2","#9DB4A7"],["#40566B","#394E62"],["#D9B8AE","#CFABA0"],["#6F5A7E","#645073"]),
}
TAPIS={
 "bancs":("Le tapis aux poissons",260,["#F3E3C4","#E06656","#E8AE3E","#2C808C"],["#F1EBDD","#8FB0C0","#E2B7A0","#3F5C86"],["#F3E8D0","#D98A66","#E3B75A","#5F8A6B"],["#F5E9E4","#C98AA0","#E9C27C","#6A5284"]),
 "bandes":("Tapis rayé",150,["#F3E4C6","#DE7A62","#EBB64C","#4F9296"],["#EDE6DA","#8FA9C4","#3F5C86","#D9A48C"],["#F4EBDD","#9BB583","#5F8A6B","#E3B75A"]),
 "berbere":("Tapis berbère",260,["#F5EEE0","#4A423C"],["#F6E9D6","#C9604A"],["#EFE8DA","#5C7FA3"]),
 "medaillon":("Grand tapis ancien",420,["#F0E0C2","#B4483A","#E0A945","#2F5F73"],["#EADFCB","#3F5C86","#D9A05E","#8E3F45"],["#EFE4CC","#4F7F62","#E3B75A","#9C4A3C"]),
 "carres":("Tapis à carrés",240,["#F3E4C6","#DE7A62","#EBB64C","#4F9296"],["#F1E8DC","#C9A3B8","#8E7FA8","#E9C27C"],["#EFE8DA","#9BB583","#5F8A6B","#D9A24E"]),
 "simple":("Tapis à liseré",180,["#F3EADA","#C9604A"],["#C9D6CB","#4F7F62"],["#D9CFE4","#7E5F96"],["#3F5C6E","#E9D9B4"],["#E9C9BC","#A85A4A"]),
 "feuilles":("Tapis de feuilles",250,["#F3E8D0","#7FA073","#D9A24E","#B4583F"],["#33524C","#7FB08C","#E3B75A","#D98A66"],["#F6E6DE","#C97F8E","#8FB0A3","#E3A65E"]),
 "minous":("Tapis des minous",300,["#F6EBD5","#3B3A44","#DE7A62","#E3A35E"],["#CFE0DA","#4C5259","#E9A793","#F4EFE6"],["#F3D9D0","#5A4557","#D98A8E","#B98A66"]),
 "cercles":("Tapis rond",200,["#F4E9D3","#4F9296","#EBB64C","#DE7A62"],["#F2ECE0","#5F6E96","#C9A3B8","#E9B08C"],["#EFE9D8","#6E8F5E","#E0A945","#B4583F"]),
 "tresse":("Tapis tressé",210,["#D9BE92","#F0E2C4","#C9604A","#4F9296"],["#C9C2B4","#EFEAE0","#5F86A8","#3F4C63"],["#D9B9A6","#F4E6D8","#A85A6E","#7E5A47"]),
 "marguerite":("Tapis marguerite",230,["#8FBFB4","#FBF5E8","#F0BE4A"],["#E9A793","#FBF5E8","#F0BE4A"],["#5F7FB0","#FBF5E8","#F2CB5E"]),
 "soleil":("Tapis soleil",240,["#F6E9D0","#EBB23C","#DE7A62","#C9604A"],["#2F4A6E","#F2CB5E","#F6EFDD","#4C6B9C"]),
 "pasteque":("Tapis pastèque",260,["#E8685E","#F6F0DE","#4F8F5C","#3A2F33"],["#F0C24E","#F8F2DC","#5F9A62","#4A3A2E"]),
 "mandala":("Tapis mandala",330,["#F4E8D2","#C9604A","#E3A941","#2F7F86"],["#F1E9EE","#8E5F96","#E29AAE","#4C5F96"],["#EEF0E2","#5F8F6B","#E0B25C","#2F5F62"]),
 "peluche":("Peau de peluche",280,["#F6F0E4","#E6DCCB"],["#E9BBC4","#DDA5B0"],["#C9BBA8","#B4A38D"],["#8FA9B8","#7A95A5"]),
}
TAPIS|={
 "allee_gravier":("Allée de gravier",60,*[c for c in SOLS["gravier"][2:]]),
 "allee_paves":("Allée de pavés",90,*[c for c in SOLS["paves"][2:]]),
 "allee_dalles":("Allée de dalles",90,*[c for c in SOLS["dalles_herbe"][2:]]),
 "allee_copeaux":("Allée de copeaux",45,*[c for c in SOLS["copeaux"][2:]]),
 "terrasse_bois":("Terrasse en bois",160,*[c for c in SOLS["terrasse"][2:]]),
 "terrasse_carreaux":("Terrasse carrelée",150,["#F1E6D3","#E2D3BC","#B9A88F"],["#C9764F","#B56040","#7A4430"],["#B9C2C2","#A0ABAC","#717C7E"]),
 "parterre":("Parterre",30,*[c for c in SOLS["terre"][2:]]),
 "parterre_rond":("Parterre rond",30,*[c for c in SOLS["terre"][2:]]),
 "cour_paves":("Rond de pavés",130,*[c for c in SOLS["paves"][2:]]),
 "cour_gravier":("Rond de gravier",90,*[c for c in SOLS["gravier"][2:]]),
 "bac_a_sable":("Carré de sable",80,*[c for c in SOLS["sable"][2:]]),
}
if __name__=="__main__":
    F=json.load(open(W+"../out/revetements.json")); R={}
    for g,D in(("sols",SOLS),("papiers",PAPIERS),("tapis",TAPIS)):
        R[g]={}
        for n,(nom,prix,*c) in D.items():
            d=dict(nom=nom,prix=prix,couleurs=c,**F[g+"/"+n])
            im=cv2.resize(cv2.imread(W+f"../../maison/{g}/{n}.webp"),(256,256),interpolation=cv2.INTER_AREA).astype(np.float32)/255; b,v,r=im[...,0],im[...,1],im[...,2]; d["poids"]=[round(float((2*r*q).mean()),3) for q in((1-v)*(1-b),v*(1-b),(1-v)*b,v*b)]
            if n=="uni": d["noms"]=[q[0] for q in UNIS]
            R[g][n]=d
    json.dump(R,open(W+"../../maison/revetements.json","w"),ensure_ascii=False,separators=(",",":")); print({g:(len(R[g]),sum(len(d["couleurs"]) for d in R[g].values())) for g in R})
