package dev.akshay.apex

import android.annotation.TargetApi
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.health.connect.AggregateRecordsRequest
import android.health.connect.AggregateRecordsResponse
import android.health.connect.HealthConnectException
import android.health.connect.HealthConnectManager
import android.health.connect.TimeInstantRangeFilter
import android.health.connect.datatypes.StepsRecord
import android.os.Build
import android.os.OutcomeReceiver
import android.os.ext.SdkExtensions
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.time.Instant

private const val READ_STEPS = "android.permission.health.READ_STEPS"
private const val MANAGE_HEALTH = "android.health.connect.action.MANAGE_HEALTH_PERMISSIONS"
private const val STEPS_REQUEST = 4280

internal class StepsBridge(private val activity: MainActivity, messenger: BinaryMessenger) {
    private var permissionResult: MethodChannel.Result? = null

    init {
        MethodChannel(messenger, "dev.akshay.apex/activity").setMethodCallHandler { call, result ->
            try {
                val available = Build.VERSION.SDK_INT >= 34 && HealthConnect34.available(activity)
                when (call.method) {
                    "stepsStatus" -> result.success(mapOf(
                        "available" to available,
                        "granted" to (available && granted()),
                        "phoneSteps" to (available && HealthConnect34.phoneSteps())
                    ))
                    "requestSteps" -> {
                        if (!available) {
                            result.error("unavailable", "Health Connect unavailable", null)
                        } else if (granted()) {
                            result.success(true)
                        } else if (permissionResult != null) {
                            result.error("busy", "Permission request already open", null)
                        } else {
                            permissionResult = result
                            try {
                                activity.requestPermissions(arrayOf(READ_STEPS), STEPS_REQUEST)
                            } catch (e: Exception) {
                                permissionResult = null
                                result.error("permission", "Open Health Connect permissions in Settings", null)
                            }
                        }
                    }
                    "manageSteps" -> {
                        if (!available) result.error("unavailable", "Health Connect unavailable", null)
                        else {
                            activity.startActivity(Intent(MANAGE_HEALTH).putExtra(Intent.EXTRA_PACKAGE_NAME, activity.packageName))
                            result.success(null)
                        }
                    }
                    "readSteps" -> {
                        val start = call.argument<Number>("start")?.toLong()
                        val end = call.argument<Number>("end")?.toLong()
                        if (!available || !granted()) {
                            result.error("permission", "Steps permission not granted", null)
                        } else if (start == null || end == null || start < 0 ||
                            end <= start || end > System.currentTimeMillis() ||
                            end - start > 26L * 60 * 60 * 1000) {
                            result.error("range", "Invalid daily window", null)
                        } else {
                            HealthConnect34.read(activity, start, end, result)
                        }
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("health_connect", "Health Connect unavailable", null)
            }
        }
    }

    private fun granted(): Boolean =
        activity.checkSelfPermission(READ_STEPS) == PackageManager.PERMISSION_GRANTED

    fun onPermissionResult(requestCode: Int) {
        if (requestCode == STEPS_REQUEST) {
            val result = permissionResult
            permissionResult = null
            result?.success(granted())
        }
    }
}

// Keep references to Android 14 Health Connect APIs in an API-gated class.
@TargetApi(34)
private object HealthConnect34 {
    fun available(context: Context): Boolean =
        context.getSystemService(HealthConnectManager::class.java) != null

    fun phoneSteps(): Boolean =
        SdkExtensions.getExtensionVersion(Build.VERSION_CODES.UPSIDE_DOWN_CAKE) >= 20

    fun read(context: Context, start: Long, end: Long, result: MethodChannel.Result) {
        val manager = context.getSystemService(HealthConnectManager::class.java)
        if (manager == null) {
            result.error("unavailable", "Health Connect unavailable", null)
            return
        }
        val filter = TimeInstantRangeFilter.Builder()
            .setStartTime(Instant.ofEpochMilli(start))
            .setEndTime(Instant.ofEpochMilli(end)).build()
        // No origin filter: use Android's deduplicated aggregation across the
        // available phone/wearable sources. No raw activity records are read.
        val request = AggregateRecordsRequest.Builder<Long>(filter)
            .addAggregationType(StepsRecord.STEPS_COUNT_TOTAL).build()
        manager.aggregate(request, context.mainExecutor,
            object : OutcomeReceiver<AggregateRecordsResponse<Long>, HealthConnectException> {
                override fun onResult(response: AggregateRecordsResponse<Long>) {
                    result.success(response.get(StepsRecord.STEPS_COUNT_TOTAL))
                }
                override fun onError(error: HealthConnectException) {
                    result.error("health_connect", "Step total unavailable", null)
                }
            })
    }
}
