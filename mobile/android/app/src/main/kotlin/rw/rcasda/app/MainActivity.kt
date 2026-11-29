package rw.rcasda.app

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterShellArgs
import android.os.Build

class MainActivity : FlutterActivity() {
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
