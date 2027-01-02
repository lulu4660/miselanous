package fr.portage.symplect3d

import android.app.Application
import android.graphics.Bitmap
import android.media.MediaPlayer
import android.os.SystemClock
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.Locale

/** Le numéro du personnage dans `natif/src/rendu.rs`, après les deux scènes du moteur. */
const val PROMENADE = 2
private const val IPS = 30

/** Des valeurs de -1 à 1, dans l'ordre de `Mensurations` (`personnage/src/formes.rs`). */
data class Silhouette(val valeurs: List<Float>) {
    fun avec(i: Int, v: Float) = Silhouette(valeurs.toMutableList().also { it[i] = v })

    companion object {
        val reglages = listOf("Poitrine", "Épaules", "Bras", "Taille", "Ventre", "Hanches", "Fesses", "Jambes")
        /** L'ordre des curseurs à l'écran. */
        val ordre = listOf("Poitrine", "Fesses", "Ventre", "Hanches", "Taille", "Jambes", "Bras", "Épaules").map(reglages::indexOf)
        private fun de(vararg v: Float) = Silhouette(v.toList())
        val moyenne = Silhouette(List(reglages.size) { 0f })
        val modeles = listOf(
            moyenne to "Moyenne",
            de(-.5f, -.2f, -.7f, -.8f, -.7f, -.6f, -.5f, -.8f) to "Mince",
            de(-.3f, .8f, .5f, -.5f, -.8f, -.2f, .3f, .5f) to "Sportive",
            de(.6f, 0f, .1f, -.4f, -.1f, .7f, .6f, .3f) to "Galbée",
            de(.7f, .3f, 1f, .8f, .7f, .8f, .7f, 1f) to "Ronde",
        )
    }
}

data class Paire(val beauty: Bitmap, val clay: Bitmap)

class Exemple(o: JSONObject) {
    val id: String = o.getString("id")
    val titre: String = o.getString("titre")
    val texte: String = o.getString("texte")
    val groupe: String = o.getString("groupe")
    val args: String = o.getString("args")
    val serie = o.optBoolean("images")
    val fixe = o.optBoolean("fixe")
    val long = o.optBoolean("long")
}

enum class Taille(val nom: String, val l: Int, val h: Int) {
    P("640 × 360", 640, 360), M("1280 × 720", 1280, 720),
    G("1920 × 1080", 1920, 1080), XG("3840 × 2160", 3840, 2160),
}

/** Un programme en cours ou fini : son journal et ses fichiers. */
class Travail {
    val journal = mutableStateListOf<String>()
    var fichiers by mutableStateOf<List<File>>(emptyList())
    var enCours by mutableStateOf(false)
    /** Rien avant le premier lancement, sinon la façon dont il s'est terminé. */
    var bilan by mutableStateOf("")
    var programme: Programme? = null
    var arrete = false
}

class Atelier(application: Application) : AndroidViewModel(application) {
    private val contexte get() = getApplication<Application>()
    val exemples: List<Exemple> = contexte.assets.open("exemples.json").bufferedReader().readText()
        .let(::JSONArray).let { t -> List(t.length()) { Exemple(t.getJSONObject(it)) } }

    // ---- Scènes ----
    var scene by mutableIntStateOf(0); private set
    var seconde by mutableFloatStateOf(0f); private set
    /** La promenade se referme en boucle après 30 foulées, soit 32 secondes. */
    val duree get() = if (scene == PROMENADE) 32f else 30f
    // Le personnage garde son allure d'une ouverture à l'autre.
    private val memoire = application.getSharedPreferences("personnage", 0)
    var silhouette by mutableStateOf(
        Silhouette(Silhouette.reglages.indices.map { memoire.getFloat("reglage$it", 0f) })
    ); private set
    var tenue by mutableIntStateOf(memoire.getInt("tenue", 0)); private set
    /** En degrés, ajoutés au tour de caméra de la scène. */
    var angle by mutableFloatStateOf(0f); private set
    private val allure get() = floatArrayOf(tenue.toFloat(), angle, *silhouette.valeurs.toFloatArray())
    var gpu by mutableStateOf(false); private set
    /** Le personnage n'existe que pour le processeur. */
    private val surGpu get() = gpu && scene != PROMENADE
    var nomGpu by mutableStateOf<String?>(null); private set
    var erreurGpu by mutableStateOf<String?>(null); private set
    var gpuLogiciel by mutableStateOf(false); private set
    var flou by mutableStateOf(false); private set
    var taille by mutableStateOf(Taille.G)
    var echantillons by mutableIntStateOf(4)
    var lecture by mutableStateOf(false); private set
    var paire by mutableStateOf<Paire?>(null); private set
    /** Change à chaque bande reçue, pour redessiner un bitmap qui se remplit. */
    var bandes by mutableIntStateOf(0); private set
    var progres by mutableStateOf<Float?>(null); private set
    var etat by mutableStateOf("Aperçu en préparation…"); private set
    /** L'image finale à l'écran, avec son nom de fichier. Vide pendant un aperçu. */
    var finale by mutableStateOf<String?>(null); private set
    var message by mutableStateOf<String?>(null)

    private val demandes = Channel<Boolean>(Channel.CONFLATED)
    private var numero = 0
    private var cadence = 0f

    init {
        viewModelScope.launch {
            launch(Dispatchers.Default) { chercherGpu() }
            for (final in demandes) if (final) rendreFinal() else apercu()
        }
        demandes.trySend(false)
    }

    private fun chercherGpu() {
        try {
            val (nom, pilote, calcul) = Moteur.gpu().split('\n')
            gpuLogiciel = nom.contains("software")
            nomGpu = "$nom\n$pilote\nCalcul $calcul"
            // Une puce émulée par le processeur est plus lente que le moteur du processeur.
            if (!gpuLogiciel) { gpu = true; rafraichir() }
        } catch (e: Exception) {
            erreurGpu = e.message?.replace("no suitable GPU adapter", "aucune puce compatible trouvée") ?: "erreur inconnue"
        }
    }

    private fun rafraichir() { if (progres == null) demandes.trySend(false) }
    fun choisirScene(i: Int) { scene = i; seconde = seconde.coerceAtMost(duree); rafraichir() }
    fun choisirSilhouette(s: Silhouette) {
        silhouette = s
        memoire.edit().apply { s.valeurs.forEachIndexed { i, v -> putFloat("reglage$i", v) } }.apply()
        rafraichir()
    }
    fun choisirTenue(t: Int) { tenue = t; memoire.edit().putInt("tenue", t).apply(); rafraichir() }
    fun choisirAngle(a: Float) { angle = a; rafraichir() }
    fun choisirSeconde(s: Float) { seconde = s.coerceIn(0f, duree); rafraichir() }
    fun choisirGpu(oui: Boolean) { gpu = oui; rafraichir() }
    fun choisirFlou(oui: Boolean) { flou = oui; rafraichir() }
    fun lire(oui: Boolean) { lecture = oui; cadence = 0f; rafraichir() }
    fun calculer() { lecture = false; progres = 0f; Moteur.annuler(numero); demandes.trySend(true) }
    fun annulerRendu() = Moteur.annuler(numero)

    private val image get() = (seconde * IPS).toInt()
    private val obturateur get() = if (flou) 2 else 0
    private val nomScene get() = arrayOf("coucher", "rivage", "promenade")[scene]

    private suspend fun lancer(p: Paire, spp: Int, surGpu: Boolean): Result<String> {
        val n = ++numero
        val (s, i, o) = Triple(scene, image, obturateur)
        val a = allure
        return withContext(Dispatchers.Default) {
            runCatching { Moteur.rendre(n, s, surGpu, i, spp, o, a, p.beauty, p.clay) }
        }
    }

    private fun nouvelle(l: Int, h: Int) =
        Paire(Bitmap.createBitmap(l, h, Bitmap.Config.ARGB_8888), Bitmap.createBitmap(l, h, Bitmap.Config.ARGB_8888))

    private suspend fun apercu() {
        if (progres != null) return
        val debut = SystemClock.elapsedRealtime()
        // Le flou a besoin de plusieurs instants par pixel pour se voir.
        val p = nouvelle(480, 270)
        val surGpu = surGpu
        val qa = lancer(p, if (flou) 4 else 1, surGpu).getOrElse { return echec(it, surGpu) }
        if (qa.isEmpty() || progres != null) return
        paire = p; finale = null
        val ms = (SystemClock.elapsedRealtime() - debut).coerceAtLeast(1)
        etat = "Aperçu ${if (surGpu) "GPU" else "CPU"} en $ms ms"
        if (lecture) {
            delay((1000L / IPS - ms).coerceAtLeast(1))
            val passe = SystemClock.elapsedRealtime() - debut
            cadence = if (cadence == 0f) 1000f / passe else cadence * 0.85f + 150f / passe
            etat = String.format(Locale.FRENCH, "%s, %.0f images/s", if (surGpu) "GPU" else "CPU", cadence)
            if (lecture) { seconde = (seconde + passe / 1000f) % duree; demandes.trySend(false) }
        }
    }

    private suspend fun rendreFinal() {
        val debut = SystemClock.elapsedRealtime()
        val (t, spp, surGpu) = Triple(taille, echantillons, surGpu)
        val nom = "${nomScene}_${image}_${t.l}x${t.h}_${spp}spp"
        try {
            val p = nouvelle(t.l, t.h)
            paire = p; finale = null; etat = "Rendu en cours…"
            val suivi = viewModelScope.launch {
                while (isActive) { progres = Moteur.progres() / 1000f; bandes++; delay(80) }
            }
            val resultat = try { lancer(p, spp, surGpu) } finally { suivi.cancel() }
            progres = null; bandes++
            val qa = resultat.getOrElse { return echec(it, surGpu) }
            if (qa.isEmpty()) { etat = "Rendu annulé"; return }
            val duree = (SystemClock.elapsedRealtime() - debut) / 1000f
            val bon = JSONObject(qa).getBoolean("pass")
            finale = nom
            etat = String.format(
                Locale.FRENCH, "%s, %d éch., %s en %.1f s. Contrôle qualité : %s",
                t.nom, spp, if (surGpu) "GPU" else "CPU", duree, if (bon) "réussi" else "échoué",
            )
        } catch (_: OutOfMemoryError) {
            etat = "Mémoire insuffisante pour ${t.nom}. Choisissez une taille plus petite."
        } finally {
            progres = null
        }
    }

    private fun echec(e: Throwable, surGpu: Boolean) {
        lecture = false
        if (surGpu) {
            erreurGpu = e.message; gpu = false
            message = "Le GPU a échoué, retour au processeur."
            demandes.trySend(false)
        } else etat = "Échec du rendu : ${e.message}"
    }

    fun enregistrerRendu() {
        val (nom, p) = (finale ?: return) to (paire ?: return)
        ecrire("Beauty et Clay enregistrées dans Images/symplect3d") {
            publierImage(contexte, "${nom}_beauty.png", p.beauty)
            publierImage(contexte, "${nom}_clay.png", p.clay)
        }
    }

    private fun ecrire(reussite: String, action: () -> Unit) {
        viewModelScope.launch {
            message = withContext(Dispatchers.IO) { runCatching(action) }
                .fold({ reussite }, { "Enregistrement impossible : ${it.message}" })
        }
    }

    // ---- Programmes : exemples, sons et console ----
    val travaux = HashMap<String, Travail>()
    fun travail(cle: String) = travaux.getOrPut(cle) { Travail() }
    /** Un seul à la fois : chacun occupe déjà tous les cœurs. */
    var actif by mutableStateOf<String?>(null); private set

    fun executer(cle: String, programme: String, arguments: List<String>, garder: Boolean = false, fin: (Travail) -> Unit = {}): Job? {
        if (actif != null) { message = "Un calcul est déjà en cours."; return null }
        actif = cle
        val t = travail(cle)
        t.journal.clear(); t.fichiers = emptyList(); t.bilan = ""; t.arrete = false; t.enCours = true
        return viewModelScope.launch {
            val debut = SystemClock.elapsedRealtime()
            val dossier = dossier(cle)
            val code = withContext(Dispatchers.IO) {
                runCatching {
                    if (!garder) dossier.deleteRecursively()
                    dossier.mkdirs()
                    val p = Programme(contexte, programme, arguments, dossier)
                    t.programme = p
                    if (t.arrete) p.arreter()
                    p.suivre { ligne -> viewModelScope.launch { t.journal += ligne; if (t.journal.size > 2000) t.journal.removeAt(0) } }
                }
            }
            t.fichiers = withContext(Dispatchers.IO) {
                dossier.walk().filter { it.isFile && it.length() > 0 && !it.name.endsWith(".tmp") }.sortedBy { it.path }.toList()
            }
            val duree = String.format(Locale.FRENCH, "%.1f s", (SystemClock.elapsedRealtime() - debut) / 1000f)
            t.bilan = code.fold(
                { if (t.arrete) "Arrêté" else if (it == 0) "Terminé en $duree" else "Échec après $duree (code $it)" },
                { "Lancement impossible : ${it.message}" },
            )
            t.programme = null; t.enCours = false; actif = null
            if (code.getOrNull() == 0) fin(t)
        }
    }

    /** Pour la console, dont les fichiers restent d'une commande à l'autre. */
    fun vider(cle: String) { dossier(cle).deleteRecursively(); travaux.remove(cle) }

    fun dossier(cle: String) = File(contexte.filesDir, "sorties/$cle")
    fun arreter(cle: String) { travail(cle).run { arrete = true; programme?.arreter() } }

    fun lancerExemple(e: Exemple, t: Taille, spp: Int, images: Int) {
        val valeurs = mapOf(
            "w" to t.l, "h" to t.h, "s" to spp, "n" to images, "out" to dossier(e.id).path,
            "any" to if (gpuLogiciel) " any" else "",
        )
        val ligne = valeurs.entries.fold(e.args) { a, (k, v) -> a.replace("{$k}", "$v") }
        executer(e.id, "ex_${e.id}", ligne.split(' ').filter { it.isNotEmpty() })
    }

    fun enregistrerFichiers(cle: String, fichiers: List<File>) = ecrire(
        if (fichiers.size == 1) "Fichier enregistré (dossier symplect3d)" else "${fichiers.size} fichiers enregistrés (dossiers symplect3d)"
    ) { fichiers.forEach { publierFichier(contexte, cle, it) } }

    // ---- Son ----
    private var lecteur: MediaPlayer? = null
    var joue by mutableStateOf<String?>(null); private set

    fun jouer(fichier: File) {
        taire()
        try {
            lecteur = MediaPlayer().apply {
                setDataSource(fichier.path); prepare(); start()
                setOnCompletionListener { taire() }
            }
            joue = fichier.path
        } catch (e: Exception) { taire(); message = "Lecture impossible : ${e.message}" }
    }

    fun taire() { lecteur?.release(); lecteur = null; joue = null }

    override fun onCleared() {
        Moteur.annuler(Int.MAX_VALUE)
        travaux.values.forEach { it.programme?.arreter() }
        taire()
    }
}
