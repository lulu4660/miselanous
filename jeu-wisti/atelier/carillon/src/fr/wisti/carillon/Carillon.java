package fr.wisti.carillon;

import android.Manifest;
import android.app.Activity;
import android.app.NotificationManager;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.os.Build;
import android.provider.Settings;
import android.view.View;
import android.view.Window;
import android.view.WindowManager;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

/** Ce que le jeu demande au téléphone : de petites nouvelles des chats, même quand le jeu est fermé. */
public class Carillon extends GodotPlugin {
    private static final int DEMANDE = 4201;
    static volatile boolean devant = false; // le jeu est à l'écran : inutile de sonner

    public Carillon(Godot godot) {
        super(godot);
    }

    @Override
    public String getPluginName() {
        return "Carillon";
    }

    @Override
    public View onMainCreate(Activity activity) {
        devant = true;
        activity.runOnUiThread(() -> soixante(activity.getWindow()));
        return null;
    }

    /** L'écran bat soixante fois par seconde, comme le jeu, et n'accélère pas quand on le touche. */
    private static void soixante(Window fenetre) {
        WindowManager.LayoutParams p = fenetre.getAttributes();
        p.preferredRefreshRate = 60f;
        fenetre.setAttributes(p);
        if (Build.VERSION.SDK_INT >= 35) {
            fenetre.setFrameRateBoostOnTouchEnabled(false);
        }
    }

    @Override
    public void onMainResume() {
        devant = true;
    }

    @Override
    public void onMainPause() {
        devant = false;
    }

    /** Le joueur a-t-il dit oui ? */
    @UsedByGodot
    public boolean permis() {
        Context c = getContext();
        return c != null && Sonneur.permis(c);
    }

    /** La question du téléphone. Elle ne s'affiche que si l'on n'a pas déjà dit non deux fois. */
    @UsedByGodot
    public void demande() {
        final Activity a = getActivity();
        if (a == null || Build.VERSION.SDK_INT < 33 || permis()) {
            return;
        }
        a.runOnUiThread(() -> a.requestPermissions(new String[] {Manifest.permission.POST_NOTIFICATIONS}, DEMANDE));
    }

    /** Les réglages du téléphone, à la page de ce jeu : pour changer d'avis. */
    @UsedByGodot
    public void reglages() {
        Activity a = getActivity();
        if (a == null) {
            return;
        }
        Intent i = new Intent();
        if (Build.VERSION.SDK_INT >= 26) {
            i.setAction(Settings.ACTION_APP_NOTIFICATION_SETTINGS);
            i.putExtra(Settings.EXTRA_APP_PACKAGE, a.getPackageName());
        } else {
            i.setAction(Settings.ACTION_APPLICATION_DETAILS_SETTINGS);
            i.setData(android.net.Uri.fromParts("package", a.getPackageName(), null));
        }
        a.startActivity(i);
    }

    /** Tout ce qui sonnera d'ici là : [{"quand": secondes, "titre": "", "mots": "", "image": "chemin"}]. */
    @UsedByGodot
    public void regle(String liste) {
        Context c = getContext();
        if (c != null) {
            Sonneur.regle(c, liste);
        }
    }

    /** On est revenu : plus rien à dire, et ce qui est affiché s'en va. */
    @UsedByGodot
    public void efface() {
        Context c = getContext();
        if (c == null) {
            return;
        }
        Sonneur.regle(c, "[]");
        NotificationManager n = (NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE);
        n.cancelAll();
    }

    /** Combien attendent encore (pour les essais). */
    @UsedByGodot
    public int attendent() {
        Context c = getContext();
        return c == null ? 0 : Sonneur.combien(c);
    }

    static boolean accorde(Context c) {
        return Build.VERSION.SDK_INT < 33
                || c.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED;
    }
}
