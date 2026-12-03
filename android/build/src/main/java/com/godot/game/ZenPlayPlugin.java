package com.godot.game;

import android.Manifest;
import android.app.Activity;
import android.app.AlarmManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.net.ConnectivityManager;
import android.net.Network;
import android.net.NetworkCapabilities;
import android.os.Build;
import android.util.Log;

import androidx.annotation.NonNull;
import androidx.core.app.ActivityCompat;
import androidx.core.content.ContextCompat;

import com.android.billingclient.api.AcknowledgePurchaseParams;
import com.android.billingclient.api.BillingClient;
import com.android.billingclient.api.BillingClientStateListener;
import com.android.billingclient.api.BillingFlowParams;
import com.android.billingclient.api.BillingResult;
import com.android.billingclient.api.PendingPurchasesParams;
import com.android.billingclient.api.ProductDetails;
import com.android.billingclient.api.Purchase;
import com.android.billingclient.api.PurchasesUpdatedListener;
import com.android.billingclient.api.QueryProductDetailsParams;
import com.android.billingclient.api.QueryProductDetailsResult;
import com.android.billingclient.api.QueryPurchasesParams;
import com.google.android.gms.tasks.Task;
import com.google.android.play.core.review.ReviewInfo;
import com.google.android.play.core.review.ReviewManager;
import com.google.android.play.core.review.ReviewManagerFactory;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

import java.util.Calendar;
import java.util.Collections;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

/**
 * Native Google Play & Android Platform Plugin for Zen Mahjong.
 * Handles:
 *  - Google Play In-App Review API
 *  - Google Play Billing v7 ("remove_ads" one-time IAP)
 *  - Native Android Share Sheet
 *  - Local Daily Streak Reminder Notifications
 *  - Network Connectivity Detection
 */
public class ZenPlayPlugin extends GodotPlugin implements PurchasesUpdatedListener {
	private static final String TAG = "ZenPlayPlugin";
	private static final String PREFS_NAME = "zen_mahjong_play_prefs";
	private static final String KEY_REMOVE_ADS = "remove_ads_owned";
	private static final String SKU_REMOVE_ADS = "remove_ads";
	private static final int REQ_NOTIF_PERMISSION = 9042;
	private static final int REMINDER_REQUEST_CODE = 7001;

	private BillingClient billingClient;
	private ProductDetails removeAdsProductDetails;
	private boolean isBillingConnected = false;

	public ZenPlayPlugin(Godot godot) {
		super(godot);
	}

	@NonNull
	@Override
	public String getPluginName() {
		return "ZenPlayPlugin";
	}

	@NonNull
	@Override
	public Set<SignalInfo> getPluginSignals() {
		Set<SignalInfo> signals = new HashSet<>();
		signals.add(new SignalInfo("in_app_review_completed"));
		signals.add(new SignalInfo("remove_ads_purchased"));
		signals.add(new SignalInfo("remove_ads_price_loaded", String.class));
		signals.add(new SignalInfo("billing_error", String.class));
		signals.add(new SignalInfo("notification_permission_result", Boolean.class));
		return signals;
	}

	/* ====================================================================== */
	/*                           NETWORK STATUS                               */
	/* ====================================================================== */

	@UsedByGodot
	public boolean isOnline() {
		final Activity activity = getActivity();
		if (activity == null) return false;
		try {
			ConnectivityManager cm = (ConnectivityManager) activity.getSystemService(Context.CONNECTIVITY_SERVICE);
			if (cm == null) return false;
			if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
				Network active = cm.getActiveNetwork();
				if (active == null) return false;
				NetworkCapabilities caps = cm.getNetworkCapabilities(active);
				if (caps == null) return false;
				return caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
						&& (caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)
						|| caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR)
						|| caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET));
			} else {
				android.net.NetworkInfo info = cm.getActiveNetworkInfo();
				return info != null && info.isConnected();
			}
		} catch (Exception e) {
			Log.w(TAG, "Error checking connectivity", e);
			return false;
		}
	}

	/* ====================================================================== */
	/*                      GOOGLE PLAY IN-APP REVIEW                         */
	/* ====================================================================== */

	@UsedByGodot
	public void requestInAppReview() {
		final Activity activity = getActivity();
		if (activity == null) return;

		activity.runOnUiThread(() -> {
			try {
				ReviewManager manager = ReviewManagerFactory.create(activity);
				Task<ReviewInfo> request = manager.requestReviewFlow();
				request.addOnCompleteListener(task -> {
					if (task.isSuccessful()) {
						ReviewInfo reviewInfo = task.getResult();
						Task<Void> flow = manager.launchReviewFlow(activity, reviewInfo);
						flow.addOnCompleteListener(flowTask -> {
							Log.i(TAG, "Google Play In-App Review flow finished");
							emitSignal("in_app_review_completed");
						});
					} else {
						Log.w(TAG, "In-App Review flow unavailable", task.getException());
						emitSignal("in_app_review_completed");
					}
				});
			} catch (Exception e) {
				Log.e(TAG, "Exception launching In-App Review", e);
				emitSignal("in_app_review_completed");
			}
		});
	}

	/* ====================================================================== */
	/*                        NATIVE SHARE SHEET                              */
	/* ====================================================================== */

	@UsedByGodot
	public void shareText(final String subject, final String body) {
		final Activity activity = getActivity();
		if (activity == null) return;

		activity.runOnUiThread(() -> {
			try {
				Intent sendIntent = new Intent(Intent.ACTION_SEND);
				sendIntent.setType("text/plain");
				if (subject != null && !subject.isEmpty()) {
					sendIntent.putExtra(Intent.EXTRA_SUBJECT, subject);
				}
				sendIntent.putExtra(Intent.EXTRA_TEXT, body != null ? body : "");
				Intent shareIntent = Intent.createChooser(sendIntent, "Share Zen Mahjong");
				activity.startActivity(shareIntent);
			} catch (Exception e) {
				Log.e(TAG, "Failed to launch Android share sheet", e);
			}
		});
	}

	/* ====================================================================== */
	/*                     GOOGLE PLAY BILLING (REMOVE ADS)                   */
	/* ====================================================================== */

	@UsedByGodot
	public void initializeBilling() {
		final Activity activity = getActivity();
		if (activity == null) return;

		activity.runOnUiThread(() -> {
			try {
				if (billingClient == null) {
					PendingPurchasesParams pendingParams = PendingPurchasesParams.newBuilder()
							.enableOneTimeProducts()
							.build();
					billingClient = BillingClient.newBuilder(activity)
							.setListener(this)
							.enablePendingPurchases(pendingParams)
							.build();
				}

				if (billingClient.isReady()) {
					isBillingConnected = true;
					queryRemoveAdsProduct();
					queryOwnedPurchases();
					return;
				}

				billingClient.startConnection(new BillingClientStateListener() {
					@Override
					public void onBillingSetupFinished(@NonNull BillingResult billingResult) {
						if (billingResult.getResponseCode() == BillingClient.BillingResponseCode.OK) {
							isBillingConnected = true;
							Log.i(TAG, "Google Play Billing connected");
							queryRemoveAdsProduct();
							queryOwnedPurchases();
						} else {
							isBillingConnected = false;
							Log.w(TAG, "Billing setup error: " + billingResult.getDebugMessage());
						}
					}

					@Override
					public void onBillingServiceDisconnected() {
						isBillingConnected = false;
						Log.w(TAG, "Billing service disconnected");
					}
				});
			} catch (Exception e) {
				Log.e(TAG, "Error initializing BillingClient", e);
			}
		});
	}

	private void queryRemoveAdsProduct() {
		if (billingClient == null || !billingClient.isReady()) return;

		QueryProductDetailsParams.Product product = QueryProductDetailsParams.Product.newBuilder()
				.setProductId(SKU_REMOVE_ADS)
				.setProductType(BillingClient.ProductType.INAPP)
				.build();

		QueryProductDetailsParams params = QueryProductDetailsParams.newBuilder()
				.setProductList(Collections.singletonList(product))
				.build();

		billingClient.queryProductDetailsAsync(params, (billingResult, queryProductDetailsResult) -> {
			List<ProductDetails> productDetailsList = queryProductDetailsResult != null
					? queryProductDetailsResult.getProductDetailsList()
					: null;
			if (billingResult.getResponseCode() == BillingClient.BillingResponseCode.OK
					&& productDetailsList != null && !productDetailsList.isEmpty()) {
				removeAdsProductDetails = productDetailsList.get(0);
				ProductDetails.OneTimePurchaseOfferDetails offer =
						removeAdsProductDetails.getOneTimePurchaseOfferDetails();
				if (offer != null && offer.getFormattedPrice() != null) {
					emitSignal("remove_ads_price_loaded", offer.getFormattedPrice());
				}
			} else {
				Log.w(TAG, "Could not query product details for " + SKU_REMOVE_ADS + ": " + billingResult.getDebugMessage());
			}
		});
	}

	private void queryOwnedPurchases() {
		if (billingClient == null || !billingClient.isReady()) return;

		QueryPurchasesParams params = QueryPurchasesParams.newBuilder()
				.setProductType(BillingClient.ProductType.INAPP)
				.build();

		billingClient.queryPurchasesAsync(params, (billingResult, purchasesList) -> {
			if (billingResult.getResponseCode() == BillingClient.BillingResponseCode.OK && purchasesList != null) {
				for (Purchase purchase : purchasesList) {
					handlePurchase(purchase);
				}
			}
		});
	}

	@UsedByGodot
	public void purchaseRemoveAds() {
		final Activity activity = getActivity();
		if (activity == null) return;

		activity.runOnUiThread(() -> {
			if (isRemoveAdsOwned()) {
				emitSignal("remove_ads_purchased");
				return;
			}
			if (billingClient == null || !billingClient.isReady() || !isBillingConnected) {
				initializeBilling();
				emitSignal("billing_error", "Store is connecting — please try again in a moment.");
				return;
			}
			if (removeAdsProductDetails == null) {
				queryRemoveAdsProduct();
				emitSignal("billing_error", "Remove Ads product is not yet configured in Google Play Console.");
				return;
			}
			try {
				BillingFlowParams.ProductDetailsParams productDetailsParams =
						BillingFlowParams.ProductDetailsParams.newBuilder()
								.setProductDetails(removeAdsProductDetails)
								.build();
				BillingFlowParams flowParams = BillingFlowParams.newBuilder()
						.setProductDetailsParamsList(Collections.singletonList(productDetailsParams))
						.build();
				BillingResult result = billingClient.launchBillingFlow(activity, flowParams);
				if (result.getResponseCode() != BillingClient.BillingResponseCode.OK) {
					emitSignal("billing_error", "Unable to start purchase: " + result.getDebugMessage());
				}
			} catch (Exception e) {
				Log.e(TAG, "Error launching billing flow", e);
				emitSignal("billing_error", "Purchase could not be started.");
			}
		});
	}

	@UsedByGodot
	public void restorePurchases() {
		if (billingClient == null || !billingClient.isReady()) {
			initializeBilling();
		} else {
			queryOwnedPurchases();
		}
	}

	@UsedByGodot
	public boolean isRemoveAdsOwned() {
		final Activity activity = getActivity();
		if (activity == null) return false;
		SharedPreferences prefs = activity.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE);
		return prefs.getBoolean(KEY_REMOVE_ADS, false);
	}

	private void setRemoveAdsOwnedLocal(boolean owned) {
		final Activity activity = getActivity();
		if (activity == null) return;
		SharedPreferences prefs = activity.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE);
		prefs.edit().putBoolean(KEY_REMOVE_ADS, owned).apply();
	}

	@Override
	public void onPurchasesUpdated(@NonNull BillingResult billingResult, List<Purchase> purchases) {
		int code = billingResult.getResponseCode();
		if (code == BillingClient.BillingResponseCode.OK && purchases != null) {
			for (Purchase purchase : purchases) {
				handlePurchase(purchase);
			}
		} else if (code == BillingClient.BillingResponseCode.USER_CANCELED) {
			Log.i(TAG, "User canceled Remove Ads purchase");
		} else if (code == BillingClient.BillingResponseCode.ITEM_ALREADY_OWNED) {
			setRemoveAdsOwnedLocal(true);
			emitSignal("remove_ads_purchased");
		} else {
			emitSignal("billing_error", "Billing failed (" + code + "): " + billingResult.getDebugMessage());
		}
	}

	private void handlePurchase(Purchase purchase) {
		if (purchase == null || !purchase.getProducts().contains(SKU_REMOVE_ADS)) return;
		if (purchase.getPurchaseState() == Purchase.PurchaseState.PURCHASED) {
			setRemoveAdsOwnedLocal(true);
			emitSignal("remove_ads_purchased");

			if (!purchase.isAcknowledged() && billingClient != null && billingClient.isReady()) {
				AcknowledgePurchaseParams ackParams = AcknowledgePurchaseParams.newBuilder()
						.setPurchaseToken(purchase.getPurchaseToken())
						.build();
				billingClient.acknowledgePurchase(ackParams, billingResult ->
						Log.i(TAG, "Remove Ads purchase acknowledged: " + billingResult.getResponseCode()));
			}
		}
	}

	/* ====================================================================== */
	/*                  LOCAL DAILY STREAK REMINDER ALARM                     */
	/* ====================================================================== */

	@UsedByGodot
	public void scheduleDailyReminder(final int hour, final int minute, final String title, final String body) {
		final Activity activity = getActivity();
		if (activity == null) return;

		activity.runOnUiThread(() -> {
			try {
				if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
					int perm = ContextCompat.checkSelfPermission(activity, Manifest.permission.POST_NOTIFICATIONS);
					if (perm != PackageManager.PERMISSION_GRANTED) {
						ActivityCompat.requestPermissions(
								activity,
								new String[]{Manifest.permission.POST_NOTIFICATIONS},
								REQ_NOTIF_PERMISSION
						);
					}
				}

				AlarmManager alarmManager = (AlarmManager) activity.getSystemService(Context.ALARM_SERVICE);
				if (alarmManager == null) return;

				Intent intent = new Intent(activity, DailyReminderReceiver.class);
				intent.putExtra(DailyReminderReceiver.EXTRA_TITLE, title);
				intent.putExtra(DailyReminderReceiver.EXTRA_BODY, body);

				int flags = PendingIntent.FLAG_UPDATE_CURRENT;
				if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
					flags |= PendingIntent.FLAG_IMMUTABLE;
				}
				PendingIntent pendingIntent = PendingIntent.getBroadcast(
						activity, REMINDER_REQUEST_CODE, intent, flags
				);

				Calendar cal = Calendar.getInstance();
				cal.set(Calendar.HOUR_OF_DAY, Math.max(0, Math.min(23, hour)));
				cal.set(Calendar.MINUTE, Math.max(0, Math.min(59, minute)));
				cal.set(Calendar.SECOND, 0);
				if (cal.getTimeInMillis() <= System.currentTimeMillis()) {
					cal.add(Calendar.DAY_OF_YEAR, 1);
				}

				alarmManager.setInexactRepeating(
						AlarmManager.RTC_WAKEUP,
						cal.getTimeInMillis(),
						AlarmManager.INTERVAL_DAY,
						pendingIntent
				);
				Log.i(TAG, "Scheduled daily Zen reminder at " + hour + ":" + minute);
			} catch (Exception e) {
				Log.e(TAG, "Failed to schedule daily reminder", e);
			}
		});
	}

	@UsedByGodot
	public void cancelDailyReminder() {
		final Activity activity = getActivity();
		if (activity == null) return;

		activity.runOnUiThread(() -> {
			try {
				AlarmManager alarmManager = (AlarmManager) activity.getSystemService(Context.ALARM_SERVICE);
				if (alarmManager == null) return;

				Intent intent = new Intent(activity, DailyReminderReceiver.class);
				int flags = PendingIntent.FLAG_UPDATE_CURRENT;
				if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
					flags |= PendingIntent.FLAG_IMMUTABLE;
				}
				PendingIntent pendingIntent = PendingIntent.getBroadcast(
						activity, REMINDER_REQUEST_CODE, intent, flags
				);
				alarmManager.cancel(pendingIntent);
				Log.i(TAG, "Canceled daily Zen reminder");
			} catch (Exception e) {
				Log.e(TAG, "Failed to cancel daily reminder", e);
			}
		});
	}

	@Override
	public void onMainDestroy() {
		if (billingClient != null) {
			billingClient.endConnection();
			billingClient = null;
		}
		super.onMainDestroy();
	}
}
