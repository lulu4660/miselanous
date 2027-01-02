package fr.portage.symplect3d

import android.content.ContentValues
import android.content.Context
import android.graphics.Bitmap
import android.os.Environment
import android.provider.MediaStore
import android.webkit.MimeTypeMap
import java.io.File
import java.io.IOException
import java.io.OutputStream

/** Le moteur dans ce processus. Voir `natif/src/android.rs`. */
object Moteur {
    init { System.loadLibrary("pont") }

    /** Nom de la puce, pilote et mode de calcul, sur trois lignes. */
    @Throws(IOException::class) external fun gpu(): String
    external fun progres(): Int
    /** Annule tous les rendus jusqu'à [numero] compris. */
    external fun annuler(numero: Int)
    /**
     * Remplit les deux bitmaps bande par bande. Rend le rapport QA, vide si annulé.
     * [allure] ne sert qu'au personnage : tenue, angle en degrés, puis les huit [Silhouette.valeurs].
     */
    @Throws(IOException::class)
    external fun rendre(
        numero: Int, scene: Int, gpu: Boolean, image: Int, echantillons: Int, obturateur: Int,
        allure: FloatArray, beauty: Bitmap, clay: Bitmap,
    ): String
}

/** Un programme d'origine du moteur, lancé à part : on peut donc l'arrêter à tout moment. */
class Programme(contexte: Context, nom: String, arguments: List<String>, dossier: File) {
    private val processus: Process = ProcessBuilder(
        listOf(File(contexte.applicationInfo.nativeLibraryDir, "lib$nom.so").path) + arguments
    ).directory(dossier).redirectErrorStream(true).apply {
        environment()["TMPDIR"] = contexte.cacheDir.path
        environment()["HOME"] = contexte.filesDir.path
    }.start()

    /** Passe chaque ligne affichée à [ligne] et rend le code de sortie. */
    fun suivre(ligne: (String) -> Unit): Int {
        try {
            processus.inputStream.bufferedReader().forEachLine(ligne)
        } catch (_: IOException) {
            // Le programme vient d'être arrêté.
        }
        return processus.waitFor()
    }

    fun arreter() { processus.destroyForcibly() }
}

/** Écrit un fichier visible des autres applications, sans demander de permission. */
private fun publier(contexte: Context, nom: String, image: Boolean, ecrire: (OutputStream) -> Unit) {
    val collection = if (image) MediaStore.Images.Media.EXTERNAL_CONTENT_URI
    else MediaStore.Downloads.EXTERNAL_CONTENT_URI
    val dossier = if (image) Environment.DIRECTORY_PICTURES else Environment.DIRECTORY_DOWNLOADS
    val type = MimeTypeMap.getSingleton().getMimeTypeFromExtension(nom.substringAfterLast('.'))
    val valeurs = ContentValues().apply {
        put(MediaStore.MediaColumns.DISPLAY_NAME, nom)
        put(MediaStore.MediaColumns.MIME_TYPE, type ?: "application/octet-stream")
        put(MediaStore.MediaColumns.RELATIVE_PATH, "$dossier/symplect3d")
        put(MediaStore.MediaColumns.IS_PENDING, 1)
    }
    val lieu = contexte.contentResolver
    val uri = lieu.insert(collection, valeurs) ?: throw IOException("le stockage refuse $nom")
    try {
        (lieu.openOutputStream(uri) ?: throw IOException("le stockage refuse $nom")).use(ecrire)
        lieu.update(uri, ContentValues().apply { put(MediaStore.MediaColumns.IS_PENDING, 0) }, null, null)
    } catch (e: Exception) {
        lieu.delete(uri, null, null)
        throw e
    }
}

fun publierImage(contexte: Context, nom: String, image: Bitmap) =
    publier(contexte, nom, true) { image.compress(Bitmap.CompressFormat.PNG, 100, it) }

fun publierFichier(contexte: Context, prefixe: String, fichier: File) =
    publier(contexte, "${prefixe}_${fichier.name}", fichier.extension == "png") { sortie ->
        fichier.inputStream().use { it.copyTo(sortie) }
    }
