package fr.portage.symplect3d

import android.os.Bundle
import android.view.WindowManager
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.Scaffold
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.material3.Text
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.painterResource

val Ambre = Color(0xFFF2A65A)
private val couleurs = darkColorScheme(
    primary = Ambre, onPrimary = Color(0xFF2B1600),
    secondaryContainer = Color(0xFF4A382A), onSecondaryContainer = Color(0xFFFFDDBD),
    background = Color(0xFF1B1A19), onBackground = Color(0xFFEDE8E3),
    surface = Color(0xFF1B1A19), onSurface = Color(0xFFEDE8E3),
    onSurfaceVariant = Color(0xFFB8B0A8), surfaceVariant = Color(0xFF34302D),
    surfaceContainer = Color(0xFF242220), surfaceContainerHigh = Color(0xFF2D2A28),
    surfaceContainerHighest = Color(0xFF383430), surfaceContainerLow = Color(0xFF211F1E),
    outline = Color(0xFF7D756E), outlineVariant = Color(0xFF45403B),
)

class MainActivity : ComponentActivity() {
    private val atelier: Atelier by viewModels()

    override fun onCreate(etat: Bundle?) {
        super.onCreate(etat)
        enableEdgeToEdge(SystemBarStyle.dark(0), SystemBarStyle.dark(0))
        setContent { MaterialTheme(couleurs) { Application(atelier) { veille(it) } } }
    }

    /** L'écran reste allumé pendant un calcul : en arrière-plan, Android le ralentirait. */
    private fun veille(occupe: Boolean) =
        if (occupe) window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        else window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)

    override fun onStop() { super.onStop(); atelier.lire(false); atelier.taire() }
}

@Composable
private fun Application(a: Atelier, veille: (Boolean) -> Unit) {
    var onglet by rememberSaveable { mutableIntStateOf(0) }
    var choisi by rememberSaveable { mutableStateOf<String?>(null) }
    val messages = remember { SnackbarHostState() }
    val occupe = a.progres != null || a.actif != null || a.lecture
    DisposableEffect(occupe) { veille(occupe); onDispose { veille(false) } }
    LaunchedEffect(a.message) { a.message?.let { a.message = null; messages.showSnackbar(it) } }
    LaunchedEffect(onglet) { if (onglet != 0 && a.lecture) a.lire(false) }
    val exemple = a.exemples.find { it.id == choisi }
    BackHandler(onglet == 1 && exemple != null) { choisi = null }
    Scaffold(
        snackbarHost = { SnackbarHost(messages) },
        bottomBar = {
            NavigationBar {
                listOf("Scènes" to R.drawable.onglet_scenes, "Exemples" to R.drawable.onglet_exemples,
                    "Sons" to R.drawable.onglet_sons, "Console" to R.drawable.onglet_console)
                    .forEachIndexed { i, (nom, icone) ->
                        NavigationBarItem(
                            selected = onglet == i,
                            onClick = { if (onglet == i) choisi = null; onglet = i },
                            icon = { Icon(painterResource(icone), null) },
                            label = { Text(nom) },
                        )
                    }
            }
        },
    ) { marges ->
        Box(Modifier.fillMaxSize().padding(marges)) {
            when (onglet) {
                0 -> EcranScenes(a)
                1 -> if (exemple == null) ListeExemples(a) { choisi = it.id } else EcranExemple(a, exemple) { choisi = null }
                2 -> EcranSons(a)
                else -> EcranConsole(a)
            }
        }
    }
}
