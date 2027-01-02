package live.ecran.app

import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * The app's one activity. Flutter draws in it, and the three doors to
 * what is Android's own are opened here: the finder, the place a server
 * is kept in, and the television's name. Each answers what it is asked
 * and decides nothing; what it says is read and held in Dart.
 */
class MainActivity : FlutterActivity() {
    private var finding: Finding? = null
    private var keeping: Keeping? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        val finding = Finding(applicationContext).also { this.finding = it }
        EventChannel(messenger, Channels.FINDING).setStreamHandler(finding)

        val keeping = Keeping(applicationContext).also { this.keeping = it }
        MethodChannel(messenger, Channels.KEEPING).setMethodCallHandler(keeping)

        // The maker's own name for the model, never the name its owner
        // gave the television.
        MethodChannel(messenger, Channels.DEVICE).setMethodCallHandler { call, result ->
            if (call.method == "name") result.success(Build.MODEL) else result.notImplemented()
        }
    }

    /** An activity that goes looks through no network any longer. */
    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        finding?.stop()
        finding = null
        keeping?.end()
        keeping = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
