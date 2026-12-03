package com.godot.game;

import android.Manifest;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.os.Build;
import android.util.Log;

import androidx.core.content.ContextCompat;

/**
 * Local BroadcastReceiver that displays a gentle daily Zen Mahjong streak reminder.
 */
public class DailyReminderReceiver extends BroadcastReceiver {
	private static final String TAG = "DailyReminderReceiver";
	public static final String CHANNEL_ID = "zen_daily_reminder";
	public static final int NOTIFICATION_ID = 7001;
	public static final String EXTRA_TITLE = "title";
	public static final String EXTRA_BODY = "body";

	@Override
	public void onReceive(Context context, Intent intent) {
		if (context == null) return;

		// Respect Android 13+ runtime notification permission
		if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
			int perm = ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS);
			if (perm != PackageManager.PERMISSION_GRANTED) {
				Log.i(TAG, "POST_NOTIFICATIONS not granted; skipping reminder");
				return;
			}
		}

		try {
			NotificationManager nm = (NotificationManager) context.getSystemService(Context.NOTIFICATION_SERVICE);
			if (nm == null) return;

			if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
				NotificationChannel channel = new NotificationChannel(
						CHANNEL_ID,
						"Zen Daily Reminders",
						NotificationManager.IMPORTANCE_DEFAULT
				);
				channel.setDescription("Gentle daily reminders to keep your Zen Mahjong streak alive.");
				nm.createNotificationChannel(channel);
			}

			String title = intent != null ? intent.getStringExtra(EXTRA_TITLE) : null;
			String body = intent != null ? intent.getStringExtra(EXTRA_BODY) : null;
			if (title == null || title.isEmpty()) {
				title = "Zen Mahjong Solitaire";
			}
			if (body == null || body.isEmpty()) {
				body = "Your Zen Garden awaits — play today's relaxing puzzle & keep your streak alive!";
			}

			Intent launchIntent = context.getPackageManager().getLaunchIntentForPackage(context.getPackageName());
			if (launchIntent == null) {
				launchIntent = new Intent(context, GodotApp.class);
			}
			launchIntent.setFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TOP);

			int flags = PendingIntent.FLAG_UPDATE_CURRENT;
			if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
				flags |= PendingIntent.FLAG_IMMUTABLE;
			}
			PendingIntent pendingIntent = PendingIntent.getActivity(context, 0, launchIntent, flags);

			Notification.Builder builder = (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
					? new Notification.Builder(context, CHANNEL_ID)
					: new Notification.Builder(context);

			int iconRes = context.getApplicationInfo().icon;
			if (iconRes == 0) {
				iconRes = android.R.drawable.ic_dialog_info;
			}

			builder.setSmallIcon(iconRes)
					.setContentTitle(title)
					.setContentText(body)
					.setAutoCancel(true)
					.setContentIntent(pendingIntent);

			nm.notify(NOTIFICATION_ID, builder.build());
		} catch (Exception e) {
			Log.e(TAG, "Failed to post daily reminder notification", e);
		}
	}
}
