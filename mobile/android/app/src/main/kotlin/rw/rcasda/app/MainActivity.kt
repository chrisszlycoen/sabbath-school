package rw.rcasda.app

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterShellArgs
import android.os.Build

class MainActivity : FlutterActivity() {
    private var permissionResult: io.flutter.plugin.common.MethodChannel.Result? = null
    override fun configureFlutterEngine(flutterEngine: io.flutter.embedding.engine.FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        io.flutter.plugin.common.MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "rw.rcasda.app/sabbath").setMethodCallHandler { call, result ->
            when (call.method) {
                "enable" -> {
                    if (call.argument<Boolean>("enabled") != true) {
                        SabbathReminders.cancel(this)
                        result.success(true)
                    } else if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) != android.content.pm.PackageManager.PERMISSION_GRANTED) {
                        if (permissionResult != null) result.error("BUSY", "Permission request pending", null)
                        else { permissionResult = result; requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), 781) }
                    } else result.success(getSystemService(android.app.NotificationManager::class.java).areNotificationsEnabled())
                }
                "schedule" -> {
                    val times = call.argument<List<Map<String, Number>>>("times") ?: emptyList()
                    SabbathReminders.schedule(this, times, call.argument<String>("title") ?: "Happy Sabbath", call.argument<String>("body") ?: "SabbathLight")
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }
    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 781) {
            permissionResult?.success(grantResults.firstOrNull() == android.content.pm.PackageManager.PERMISSION_GRANTED)
            permissionResult = null
        }
    }

    override fun getFlutterShellArgs(): FlutterShellArgs {
        val args = super.getFlutterShellArgs()
        // Genymotion's virtual GPU advertises framebuffer fetch but cannot
        // compile Impeller's blend shaders. Keep normal phone rendering intact.
        if (Build.HARDWARE.startsWith("vbox") || Build.MANUFACTURER.equals("Genymotion", true)) {
            args.remove("--enable-impeller=true")
            args.add("--enable-impeller=false")
        }
        return args
    }
}
