package com.onadsgroup.auraapp

import com.android.installreferrer.api.InstallReferrerClient
import com.android.installreferrer.api.InstallReferrerStateListener
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // The Play install referrer: the `referrer` the Play Store link carried, e.g.
        // "utm_source=founders_link&code=AURA42" from the Founding Creator page. Null when there
        // is none or Play can't be reached; never throws into Dart.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "aura/install_referrer")
            .setMethodCallHandler { call, result ->
                if (call.method != "get") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val client = InstallReferrerClient.newBuilder(this).build()
                var answered = false
                fun answer(value: String?) {
                    if (answered) return
                    answered = true
                    runOnUiThread { result.success(value) }
                    try { client.endConnection() } catch (_: Exception) {}
                }
                try {
                    client.startConnection(object : InstallReferrerStateListener {
                        override fun onInstallReferrerSetupFinished(code: Int) {
                            if (code == InstallReferrerClient.InstallReferrerResponse.OK) {
                                answer(try { client.installReferrer.installReferrer } catch (_: Exception) { null })
                            } else {
                                answer(null)
                            }
                        }
                        override fun onInstallReferrerServiceDisconnected() = answer(null)
                    })
                } catch (_: Exception) {
                    answer(null)
                }
            }
    }
}
