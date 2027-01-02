package fr.portage.symplect3d

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.rememberTransformableState
import androidx.compose.foundation.gestures.transformable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.FilterChip
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.FilterQuality
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.File

private fun DrawScope.image(b: Bitmap) = drawImage(
    b.asImageBitmap(), srcOffset = IntOffset.Zero, srcSize = IntSize(b.width, b.height),
    dstSize = IntSize(size.width.toInt(), size.height.toInt()), filterQuality = FilterQuality.Medium,
)

/** Beauty à gauche du trait, Clay à droite. Le trait suit le doigt. */
@Composable
fun Comparateur(paire: Paire, tic: Int, modifier: Modifier = Modifier) {
    var part by remember { mutableFloatStateOf(0.62f) }
    Box(
        modifier.fillMaxWidth().aspectRatio(paire.beauty.width.toFloat() / paire.beauty.height)
            .background(Color.Black).clipToBounds()
            .semantics { contentDescription = "Image finale à gauche, argile à droite. Glissez pour comparer." }
            .pointerInput(Unit) { detectTapGestures { part = (it.x / size.width).coerceIn(0f, 1f) } }
            .pointerInput(Unit) {
                detectHorizontalDragGestures { c, _ -> c.consume(); part = (c.position.x / size.width).coerceIn(0f, 1f) }
            },
    ) {
        Canvas(Modifier.fillMaxSize()) {
            tic // Lu ici pour redessiner à chaque bande reçue.
            val x = size.width * part
            image(paire.beauty)
            clipRect(left = x) { drawRect(Color.Black); image(paire.clay) }
            drawLine(Color.White, Offset(x, 0f), Offset(x, size.height), 1.5.dp.toPx())
            drawCircle(Color.White, 9.dp.toPx(), Offset(x, size.height / 2))
            drawCircle(Ambre, 5.dp.toPx(), Offset(x, size.height / 2))
        }
        if (part > 0.2f) Etiquette("Beauty", Modifier.align(Alignment.BottomStart))
        if (part < 0.8f) Etiquette("Clay", Modifier.align(Alignment.BottomEnd))
    }
}

@Composable
private fun Etiquette(texte: String, modifier: Modifier) = Text(
    texte, modifier.padding(8.dp).clip(RoundedCornerShape(6.dp)).background(Color(0x99000000)).padding(8.dp, 3.dp),
    color = Color.White, style = MaterialTheme.typography.labelMedium,
)

@Composable
fun Titre(texte: String) = Text(texte, Modifier.padding(top = 4.dp), style = MaterialTheme.typography.titleSmall)

@Composable
fun Note(texte: String) =
    Text(texte, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)

@Composable
fun <T> Choix(titre: String, options: List<Pair<T, String>>, choisi: T, actif: Boolean = true, choisir: (T) -> Unit) {
    Column {
        Titre(titre)
        Row(Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()), Arrangement.spacedBy(8.dp)) {
            options.forEach { (v, nom) -> FilterChip(v == choisi, { choisir(v) }, { Text(nom) }, enabled = actif) }
        }
    }
}

private fun charger(f: File, cote: Int): Bitmap? {
    val o = BitmapFactory.Options().apply { inJustDecodeBounds = true }
    BitmapFactory.decodeFile(f.path, o)
    var reduction = 1
    while (maxOf(o.outWidth, o.outHeight) / (reduction * 2) >= cote) reduction *= 2
    return BitmapFactory.decodeFile(f.path, BitmapFactory.Options().apply { inSampleSize = reduction })
}

@Composable
private fun bitmap(f: File, version: Any, cote: Int = 1280): Bitmap? =
    produceState<Bitmap?>(null, f, version) { value = withContext(Dispatchers.IO) { charger(f, cote) } }.value

/** Les boutons, le journal et les fichiers d'un programme. */
@Composable
fun Resultats(a: Atelier, cle: String, journalOuvert: Boolean = false) {
    val t = a.travail(cle)
    var ouverte by remember { mutableStateOf<File?>(null) }
    var journal by remember(cle) { mutableStateOf(journalOuvert) }
    if (t.enCours) {
        LinearProgressIndicator(Modifier.fillMaxWidth())
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text("Calcul en cours…", Modifier.weight(1f))
            OutlinedButton({ a.arreter(cle) }) { Text("Arrêter") }
        }
    }
    if (t.bilan.isNotEmpty()) Text(t.bilan, style = MaterialTheme.typography.titleMedium)

    val images = t.fichiers.filter { it.extension == "png" }
    val reste = images.toMutableList()
    // Chaque image peinte est montrée avec son argile, en vingt vues au plus.
    images.take(40).forEach { f ->
        if (f !in reste) return@forEach
        val clay = if ("beauty" in f.name) File(f.parentFile, f.name.replace("beauty", "clay")) else null
        if (clay != null && clay in images) {
            reste -= f; reste -= clay
            val (b, c) = bitmap(f, t.bilan) to bitmap(clay, t.bilan)
            if (b != null && c != null) {
                Comparateur(Paire(b, c), 0, Modifier.clip(RoundedCornerShape(10.dp)))
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.weight(1f)) { Note(f.name) }
                    TextButton({ ouverte = f }) { Text("Beauty") }
                    TextButton({ ouverte = clay }) { Text("Clay") }
                }
            }
        }
    }
    reste.take(20).forEach { f ->
        bitmap(f, t.bilan)?.let { b ->
            Canvas(
                Modifier.fillMaxWidth().aspectRatio(b.width.toFloat() / b.height).clip(RoundedCornerShape(10.dp))
                    .clickable(onClickLabel = "Agrandir") { ouverte = f }.semantics { contentDescription = f.name }
            ) { image(b) }
            Note(f.name)
        }
    }
    t.fichiers.filter { it.extension == "wav" }.forEach { f ->
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(f.name, Modifier.weight(1f))
            Button({ if (a.joue == f.path) a.taire() else a.jouer(f) }) { Text(if (a.joue == f.path) "Arrêter" else "Écouter") }
        }
    }
    val autres = t.fichiers.filter { it.extension != "png" && it.extension != "wav" }
    if (autres.isNotEmpty()) Note(
        "Autres fichiers : " + autres.take(6).joinToString { it.name } + if (autres.size > 6) " et ${autres.size - 6} de plus" else ""
    )
    if (t.fichiers.isNotEmpty()) OutlinedButton({ a.enregistrerFichiers(cle, t.fichiers) }, Modifier.fillMaxWidth()) {
        Text(if (t.fichiers.size == 1) "Enregistrer le fichier" else "Enregistrer les ${t.fichiers.size} fichiers")
    }
    if (t.journal.isNotEmpty()) {
        if (!journalOuvert) TextButton({ journal = !journal }) { Text(if (journal) "Masquer le journal" else "Voir le journal") }
        if (journal) Journal(t.journal)
    }
    ouverte?.let { Visionneuse(it, t.bilan) { ouverte = null } }
}

@Composable
private fun Journal(lignes: List<String>) {
    val vertical = rememberScrollState()
    LaunchedEffect(lignes.size) { vertical.scrollTo(vertical.maxValue) }
    SelectionContainer(
        Modifier.fillMaxWidth().heightIn(max = 420.dp).clip(RoundedCornerShape(10.dp)).background(Color(0xFF121110))
            .verticalScroll(vertical).horizontalScroll(rememberScrollState()).padding(12.dp)
    ) {
        Text(lignes.joinToString("\n"), fontFamily = FontFamily.Monospace, fontSize = 11.sp, lineHeight = 16.sp, softWrap = false)
    }
}

/** Une image en plein écran : pincer pour agrandir, toucher pour fermer. */
@Composable
fun Visionneuse(f: File, version: Any, fermer: () -> Unit) = Dialog(
    fermer, DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false)
) {
    BackHandler { fermer() }
    var zoom by remember { mutableFloatStateOf(1f) }
    var place by remember { mutableStateOf(Offset.Zero) }
    val gestes = rememberTransformableState { z, d, _ ->
        zoom = (zoom * z).coerceIn(1f, 12f)
        place = if (zoom == 1f) Offset.Zero else place + d
    }
    Box(
        Modifier.fillMaxSize().background(Color.Black).transformable(gestes)
            .pointerInput(Unit) { detectTapGestures(onDoubleTap = { zoom = if (zoom > 1f) 1f else 3f; place = Offset.Zero }, onTap = { fermer() }) },
        Alignment.Center,
    ) {
        bitmap(f, version, 4096)?.let { b ->
            Canvas(
                Modifier.aspectRatio(b.width.toFloat() / b.height)
                    .graphicsLayer { scaleX = zoom; scaleY = zoom; translationX = place.x; translationY = place.y }
            ) { image(b) }
        }
    }
}
