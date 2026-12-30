package fr.wisti.carillon;

import android.app.AlarmManager;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.os.Build;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

/**
 * Le téléphone le réveille à l'heure dite, jeu fermé ou non ; il affiche la nouvelle et se rendort. Après un
 * redémarrage du téléphone, il remet ses réveils.
 */
public class Sonneur extends BroadcastReceiver {
    private static final String CARNET = "carillon";
    private static final String LISTE = "liste";
    private static final String CANAL = "nouvelles";
    private static final String SONNE = "fr.wisti.carillon.SONNE";
    private static final int PLACES = 24; // jamais plus de réveils que ça

    @Override
    public void onReceive(Context c, Intent i) {
        String quoi = i.getAction() == null ? "" : i.getAction();
        if (SONNE.equals(quoi)) {
            int k = i.getIntExtra("k", -1);
            JSONArray l = lit(c);
            if (k >= 0 && k < l.length() && !Carillon.devant) {
                affiche(c, l.optJSONObject(k), k);
            }
        } else if (Intent.ACTION_BOOT_COMPLETED.equals(quoi) || Intent.ACTION_MY_PACKAGE_REPLACED.equals(quoi)) {
            regle(c, lit(c).toString());
        }
    }

    static boolean permis(Context c) {
        NotificationManager n = (NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE);
        return Carillon.accorde(c) && n.areNotificationsEnabled();
    }

    static JSONArray lit(Context c) {
        try {
            return new JSONArray(carnet(c).getString(LISTE, "[]"));
        } catch (JSONException e) {
            return new JSONArray();
        }
    }

    private static SharedPreferences carnet(Context c) {
        return c.getSharedPreferences(CARNET, Context.MODE_PRIVATE);
    }

    static int combien(Context c) {
        JSONArray l = lit(c);
        long ici = System.currentTimeMillis();
        int n = 0;
        for (int k = 0; k < l.length(); k++) {
            JSONObject o = l.optJSONObject(k);
            n += o != null && o.optLong("quand") * 1000L > ici ? 1 : 0;
        }
        return n;
    }

    /** Oublie les réveils d'avant, et met ceux-là. Ce qui est déjà passé ne sonne plus. */
    static void regle(Context c, String liste) {
        AlarmManager a = (AlarmManager) c.getSystemService(Context.ALARM_SERVICE);
        for (int k = 0; k < PLACES; k++) {
            PendingIntent p = reveil(c, k, PendingIntent.FLAG_NO_CREATE);
            if (p != null) {
                a.cancel(p);
                p.cancel();
            }
        }
        JSONArray l;
        try {
            l = new JSONArray(liste);
        } catch (JSONException e) {
            l = new JSONArray();
        }
        carnet(c).edit().putString(LISTE, l.toString()).apply();
        long ici = System.currentTimeMillis();
        for (int k = 0; k < Math.min(l.length(), PLACES); k++) {
            JSONObject o = l.optJSONObject(k);
            long quand = o == null ? 0L : o.optLong("quand") * 1000L;
            if (quand > ici) {
                // à quelques minutes près : le téléphone choisit le moment qui use le moins la batterie
                a.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, quand, reveil(c, k, PendingIntent.FLAG_UPDATE_CURRENT));
            }
        }
    }

    private static PendingIntent reveil(Context c, int k, int comment) {
        Intent i = new Intent(c, Sonneur.class).setAction(SONNE).putExtra("k", k);
        return PendingIntent.getBroadcast(c, 700 + k, i, comment | PendingIntent.FLAG_IMMUTABLE);
    }

    private static void affiche(Context c, JSONObject o, int k) {
        if (o == null || !permis(c)) {
            return;
        }
        NotificationManager n = (NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE);
        Notification.Builder b;
        if (Build.VERSION.SDK_INT >= 26) {
            NotificationChannel q =
                    new NotificationChannel(CANAL, "Des nouvelles des chats", NotificationManager.IMPORTANCE_DEFAULT);
            q.setDescription("Quand ils ont faim, qu'ils s'ennuient, ou qu'ils ont quelque chose à raconter.");
            n.createNotificationChannel(q);
            b = new Notification.Builder(c, CANAL);
        } else {
            b = new Notification.Builder(c);
        }
        String mots = o.optString("mots");
        b.setSmallIcon(c.getResources().getIdentifier("carillon_patte", "drawable", c.getPackageName()))
                .setContentTitle(o.optString("titre"))
                .setContentText(mots)
                .setStyle(new Notification.BigTextStyle().bigText(mots))
                .setColor(0xFFE8925A)
                .setAutoCancel(true)
                .setShowWhen(true)
                .setCategory(Notification.CATEGORY_REMINDER);
        Bitmap tete = BitmapFactory.decodeFile(o.optString("image"));
        if (tete != null) {
            b.setLargeIcon(tete);
        }
        Intent ouvre = c.getPackageManager().getLaunchIntentForPackage(c.getPackageName());
        if (ouvre != null) {
            b.setContentIntent(
                    PendingIntent.getActivity(
                            c, 699, ouvre, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE));
        }
        n.notify(o.optString("qui", "chats"), 1, b.build()); // une seule nouvelle par chat : la dernière
    }
}
