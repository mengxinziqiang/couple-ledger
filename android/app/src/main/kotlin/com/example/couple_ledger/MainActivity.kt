package com.example.couple_ledger

import android.content.Context
import android.net.wifi.WifiManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channel = "couple_ledger/wifi"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // 加入方：持有 MulticastLock，让 WiFi 芯片不过滤广播包，提高配对发现成功率
                    "acquireMulticastLock" -> result.success(acquireLock())
                    // 配对结束后释放，避免一直耗电
                    "releaseMulticastLock" -> result.success(releaseLock())
                    else -> result.notImplemented()
                }
            }
    }

    private fun acquireLock(): Boolean {
        return try {
            if (multicastLock?.isHeld == true) return true
            val wifi = applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
                ?: return false
            val lock = wifi.createMulticastLock("couple_ledger_discovery")
            lock.setReferenceCounted(false)
            lock.acquire()
            multicastLock = lock
            true
        } catch (e: Exception) {
            false
        }
    }

    private fun releaseLock(): Boolean {
        return try {
            val lock = multicastLock
            if (lock?.isHeld == true) {
                lock.release()
                multicastLock = null
            }
            true
        } catch (e: Exception) {
            false
        }
    }

    override fun onDestroy() {
        try {
            if (multicastLock?.isHeld == true) multicastLock?.release()
            multicastLock = null
        } catch (_: Exception) {
        }
        super.onDestroy()
    }

    companion object {
        private var multicastLock: WifiManager.MulticastLock? = null
    }
}
