package fr.portage.symplect3d

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Slider
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import java.util.Locale
import kotlin.math.roundToInt

private val echantillonnages = listOf(1, 4, 16, 64).map { it to "$it" }
private val tailles = Taille.entries.map { it to it.nom }

@Composable
private fun Page(contenu: @Composable () -> Unit) = Column(
    Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp), Arrangement.spacedBy(12.dp)
) { contenu() }

@Composable
fun EcranScenes(a: Atelier) = Column(Modifier.fillMaxSize()) {
    val libre = a.progres == null
    val p = a.paire
    if (p == null) Box(Modifier.fillMaxWidth().aspectRatio(16f / 9).background(MaterialTheme.colorScheme.surfaceContainer))
    else Comparateur(p, a.bandes)
    Row(Modifier.padding(start = 4.dp, end = 16.dp), verticalAlignment = Alignment.CenterVertically) {
        IconButton({ a.lire(!a.lecture) }, enabled = libre) {
            Icon(painterResource(if (a.lecture) R.drawable.pause else R.drawable.lire), if (a.lecture) "Pause" else "Animer")
        }
        Slider(
            a.seconde, { a.choisirSeconde(it) }, Modifier.weight(1f).semantics { contentDescription = "Instant de la scène" },
            enabled = libre, valueRange = 0f..a.duree,
        )
        Text(String.format(Locale.FRENCH, "%4.1f s", a.seconde), Modifier.padding(start = 12.dp), style = MaterialTheme.typography.labelLarge)
    }
    Column(
        Modifier.weight(1f).verticalScroll(rememberScrollState()).padding(horizontal = 16.dp).padding(bottom = 16.dp),
        Arrangement.spacedBy(12.dp),
    ) {
        if (a.etat.isNotEmpty()) Note(a.etat)
        a.progres?.let { avance ->
            LinearProgressIndicator({ avance }, Modifier.fillMaxWidth())
            OutlinedButton({ a.annulerRendu() }, Modifier.fillMaxWidth()) { Text("Annuler le rendu, ${(avance * 100).toInt()} %") }
        } ?: Button({ a.calculer() }, Modifier.fillMaxWidth()) { Text("Calculer en ${a.taille.nom}") }
        if (a.finale != null) OutlinedButton({ a.enregistrerRendu() }, Modifier.fillMaxWidth()) { Text("Enregistrer les deux images") }
        Choix("Scène", listOf(PROMENADE to "Personnage qui marche", 0 to "Coucher de soleil", 1 to "Rivage enneigé"), a.scene, libre, a::choisirScene)
        if (a.scene == PROMENADE) ReglagesPersonnage(a, libre)
        else {
            Choix("Calcul", if (a.nomGpu != null) listOf(false to "Processeur, référence", true to "GPU, rapide") else listOf(false to "Processeur"), a.gpu, libre, a::choisirGpu)
            if (a.gpu && a.gpuLogiciel) Note("Cette puce graphique est émulée : elle sera lente.")
            if (a.nomGpu == null) Note(a.erreurGpu?.let { "GPU indisponible : $it" } ?: "Vérification du GPU…")
        }
        Choix("Taille finale", tailles, a.taille, libre) { a.taille = it }
        Choix("Échantillons par pixel", echantillonnages, a.echantillons, libre) { a.echantillons = it }
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text("Flou de mouvement", Modifier.weight(1f))
            Switch(a.flou, a::choisirFlou, enabled = libre)
        }
        a.nomGpu?.let { Note("GPU : $it") }
        Note("symplect3d est un moteur de tuzumi minami, sous licence MIT. Cette application est un portage non officiel de la version 0.6.1.")
        var licences by rememberSaveable { mutableStateOf(false) }
        TextButton({ licences = !licences }) { Text(if (licences) "Masquer les licences" else "Voir les licences") }
        if (licences) {
            val assets = LocalContext.current.assets
            Note(remember { assets.open("licences.txt").bufferedReader().use { it.readText() } })
        }
    }
}

@Composable
private fun ReglagesPersonnage(a: Atelier, libre: Boolean) {
    Choix("Tenue", listOf(0 to "Jupe et veste", 1 to "Pull et pantalon"), a.tenue, libre, a::choisirTenue)
    Column {
        Titre("Tourner autour")
        Slider(
            a.angle, a::choisirAngle, Modifier.semantics { contentDescription = "Tourner autour" },
            enabled = libre, valueRange = -180f..180f,
        )
    }
    Choix("Silhouette", Silhouette.modeles, a.silhouette, libre, a::choisirSilhouette)
    Silhouette.ordre.forEach { i ->
        val (nom, v) = Silhouette.reglages[i] to a.silhouette.valeurs[i]
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(nom, Modifier.width(96.dp), style = MaterialTheme.typography.bodyMedium)
            Slider(
                v, { a.choisirSilhouette(a.silhouette.avec(i, it)) },
                Modifier.weight(1f).semantics { contentDescription = nom }, enabled = libre, valueRange = -1f..1f,
            )
            Text(
                String.format(Locale.FRENCH, "%+d", (v * 100).roundToInt()).replace("+0", "0"),
                Modifier.width(44.dp), textAlign = TextAlign.End, style = MaterialTheme.typography.labelLarge,
            )
        }
    }
    Note("La jupe, la veste et l'écharpe ont été simulées d'avance par le moteur, puis suivent la silhouette. Cette scène se dessine sur le processeur.")
}

@Composable
fun ListeExemples(a: Atelier, ouvrir: (Exemple) -> Unit) = LazyColumn(Modifier.fillMaxSize().padding(horizontal = 16.dp)) {
    a.exemples.groupBy { it.groupe }.forEach { (groupe, liste) ->
        item(groupe) {
            Text(groupe, Modifier.padding(top = 20.dp, bottom = 4.dp), color = Ambre, style = MaterialTheme.typography.titleMedium)
        }
        items(liste, { it.id }) { e ->
            Row(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp)).clickable { ouvrir(e) }.padding(vertical = 10.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Column(Modifier.weight(1f)) { Text(e.titre, style = MaterialTheme.typography.bodyLarge); Note(e.texte) }
                if (a.actif == e.id) Text("en cours", color = Ambre, style = MaterialTheme.typography.labelMedium)
                else if (e.long) Text("long", color = MaterialTheme.colorScheme.onSurfaceVariant, style = MaterialTheme.typography.labelMedium)
            }
        }
    }
}

@Composable
fun EcranExemple(a: Atelier, e: Exemple, retour: () -> Unit) = Page {
    var taille by rememberSaveable { mutableStateOf(Taille.P) }
    var spp by rememberSaveable { mutableIntStateOf(4) }
    var images by rememberSaveable { mutableIntStateOf(1) }
    Row(verticalAlignment = Alignment.CenterVertically) {
        IconButton(retour) { Icon(painterResource(R.drawable.retour), "Retour à la liste") }
        Text(e.titre, style = MaterialTheme.typography.headlineSmall)
    }
    Note(e.texte)
    if (!e.fixe) {
        Choix("Taille", tailles, taille) { taille = it }
        if ("{s}" in e.args) Choix("Échantillons par pixel", echantillonnages, spp) { spp = it }
        if (e.serie) Choix("Images à la suite", listOf(1, 5, 15, 30).map { it to "$it" }, images) { images = it }
    }
    if (e.long) Note("Ce calcul peut durer plusieurs minutes. Gardez l'application ouverte.")
    if (!a.travail(e.id).enCours) Button({ a.lancerExemple(e, taille, spp, images) }, Modifier.fillMaxWidth(), enabled = a.actif == null) {
        Text(if (a.actif == null) "Lancer" else "Un autre calcul est en cours")
    }
    Resultats(a, e.id)
}

private class Son(val id: String, val nom: String, val ambiance: Boolean = false)

private val sons = listOf(
    Son("impact_stone", "Choc de pierre"), Son("impact_wood", "Choc de bois"), Son("impact_metal", "Choc de métal"),
    Son("impact_glass", "Choc de verre"), Son("footstep_concrete", "Pas sur béton"), Son("footstep_limestone", "Pas sur calcaire"),
    Son("footstep_basalt", "Pas sur basalte"), Son("footstep_snow", "Pas dans la neige"), Son("water_drop", "Goutte d'eau"),
    Son("water_splash", "Éclaboussure"), Son("cloth_rustle", "Froissement de tissu"),
    Son("asmr-snow", "Neige sur les feuilles", true), Son("asmr-surf", "Vagues sur les galets", true),
    Son("balanced", "Vent ou ressac, équilibré", true), Son("legacy", "Vent ou ressac, grave", true),
)

@Composable
private fun Reglage(nom: String, valeur: Float, bornes: ClosedFloatingPointRange<Float>, changer: (Float) -> Unit) = Column {
    Titre("$nom : ${String.format(Locale.FRENCH, "%.2f", valeur)}")
    Slider(valeur, changer, Modifier.semantics { contentDescription = nom }, valueRange = bornes)
}

@Composable
fun EcranSons(a: Atelier) = Page {
    var id by rememberSaveable { mutableStateOf(sons[0].id) }
    var force by rememberSaveable { mutableFloatStateOf(0.7f) }
    var grandeur by rememberSaveable { mutableFloatStateOf(1f) }
    var humide by rememberSaveable { mutableFloatStateOf(0f) }
    var graine by rememberSaveable { mutableIntStateOf(0) }
    var duree by rememberSaveable { mutableIntStateOf(10) }
    var scene by rememberSaveable { mutableStateOf("shore") }
    val son = sons.first { it.id == id }
    val simple = id == "legacy" || id == "balanced"
    fun synthese() {
        val ligne = mutableListOf("sfx", "render", id, "--out", "${a.dossier("sons")}/$id.wav")
        fun f(x: Float) = String.format(Locale.ROOT, "%.3f", x)
        if (son.ambiance) ligne += listOf("--duration", "$duree") + if (simple) listOf("--scene", scene) else emptyList()
        else {
            ligne += listOf("--strength", f(force), "--size", f(grandeur), "--seed", "$graine")
            if (id.startsWith("footstep")) ligne += listOf("--wetness", f(humide))
        }
        a.taire()
        a.executer("sons", "symplect3d", ligne) { t -> t.fichiers.firstOrNull()?.let(a::jouer) }
    }
    Text("Sons calculés par formules", style = MaterialTheme.typography.headlineSmall)
    Choix("Effets", sons.filter { !it.ambiance }.map { it.id to it.nom }, id) { id = it }
    Choix("Ambiances", sons.filter { it.ambiance }.map { it.id to it.nom }, id) { id = it }
    if (son.ambiance) {
        Choix("Durée", listOf(5, 10, 30, 60).map { it to "$it s" }, duree) { duree = it }
        if (simple) Choix("Scène", listOf("pole" to "Vent du soir", "shore" to "Ressac"), scene) { scene = it }
    } else {
        Reglage("Force", force, 0.05f..1f) { force = it }
        Reglage("Grandeur de l'objet", grandeur, 0.25f..4f) { grandeur = it }
        if (id.startsWith("footstep")) Reglage("Humidité", humide, 0f..1f) { humide = it }
    }
    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        Button({ synthese() }, Modifier.weight(1f), enabled = a.actif == null) { Text("Écouter ce son") }
        if (!son.ambiance) OutlinedButton({ graine++; synthese() }, enabled = a.actif == null) { Text("Variante") }
    }
    Resultats(a, "sons")
}

/** Découpe une ligne comme un terminal, avec des guillemets pour les noms à espaces. */
fun decouper(ligne: String): List<String> =
    Regex("\"([^\"]*)\"|(\\S+)").findAll(ligne).map { it.groupValues[1].ifEmpty { it.groupValues[2] } }.toList()

@Composable
fun EcranConsole(a: Atelier) = Page {
    var ligne by rememberSaveable { mutableStateOf("info") }
    fun lancer() {
        val mots = decouper(ligne).let { if (it.firstOrNull() == "symplect3d") it.drop(1) else it }
        a.executer("console", "symplect3d", mots, garder = true)
    }
    val toutGpu = if (a.gpuLogiciel) " --gpu-allow-software" else ""
    Text("Ligne de commande", style = MaterialTheme.typography.headlineSmall)
    Note("Toutes les commandes du moteur d'origine. Les fichiers restent d'une commande à l'autre.")
    Choix(
        "Commandes prêtes",
        listOf(
            "info" to "Infos", "benchmark --runs 3" to "Vitesse", "autotune --runs 3" to "Cœurs utiles",
            "parity --runs 1 --width 640 --height 360$toutGpu" to "GPU contre CPU",
            "render --scene shore --frame 60 --samples 4 --proof" to "Rendu avec preuve",
            "verify out/proof.json" to "Vérifier la preuve", "sfx list" to "Liste des sons", "help" to "Aide",
        ),
        ligne,
    ) { ligne = it }
    OutlinedTextField(
        ligne, { ligne = it }, Modifier.fillMaxWidth(), label = { Text("symplect3d") },
        textStyle = MaterialTheme.typography.bodyLarge.copy(fontFamily = FontFamily.Monospace),
        keyboardOptions = KeyboardOptions(KeyboardCapitalization.None, autoCorrectEnabled = false, imeAction = ImeAction.Go),
        keyboardActions = KeyboardActions(onGo = { if (a.actif == null) lancer() }),
    )
    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        Button({ lancer() }, Modifier.weight(1f), enabled = a.actif == null) { Text("Exécuter") }
        var efface by rememberSaveable { mutableIntStateOf(0) }
        TextButton({ a.vider("console"); efface++ }, enabled = a.actif == null) { Text("Effacer les fichiers") }
        efface // Redessine la page après l'effacement.
    }
    Resultats(a, "console", journalOuvert = true)
}
