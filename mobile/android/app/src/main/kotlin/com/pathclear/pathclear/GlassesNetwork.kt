package com.pathclear.pathclear

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.net.wifi.WifiNetworkSpecifier
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** Local camera network only. Android retains the request across network loss.
 * No Wi-Fi credentials are logged, sent over BLE or written to preferences.
 */
class GlassesNetwork(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "pathclear/glasses_wifi")
    private val manager = activity.getSystemService(ConnectivityManager::class.java)
    private val main = Handler(Looper.getMainLooper())
    private var callback: ConnectivityManager.NetworkCallback? = null
    private var bound: Network? = null
    private var pending: String? = null
    private val permission get() = if (Build.VERSION.SDK_INT >= 33)
        Manifest.permission.NEARBY_WIFI_DEVICES else Manifest.permission.ACCESS_FINE_LOCATION

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "join" -> {
                    val key = call.arguments as? String
                    if (Build.VERSION.SDK_INT < 29 || key == null || key.length !in 8..63) {
                        result.error("unsupported", "Use Android Wi-Fi settings to join PathClear-Glasses.", null)
                    } else {
                        release()
                        status("requesting")
                        if (activity.checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED) {
                            request(key)
                        } else {
                            pending = key
                            val permissions = if (Build.VERSION.SDK_INT >= 33) arrayOf(permission)
                                else arrayOf(Manifest.permission.ACCESS_COARSE_LOCATION, permission)
                            activity.requestPermissions(permissions, 6403)
                        }
                        result.success(null)
                    }
                }
                "leave" -> { release(); status("idle"); result.success(null) }
                else -> result.notImplemented()
            }
        }
    }

    fun permissionResult() {
        val key = pending ?: return
        pending = null
        if (activity.checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED) request(key)
        else status("denied")
    }

    private fun status(state: String) = channel.invokeMethod("status", state)

    private fun request(key: String) {
        if (Build.VERSION.SDK_INT < 29) return
        try {
            val specifier = WifiNetworkSpecifier.Builder()
                .setSsid("PathClear-Glasses").setWpa2Passphrase(key).build()
            val request = NetworkRequest.Builder()
                .addTransportType(NetworkCapabilities.TRANSPORT_WIFI)
                .removeCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
                .setNetworkSpecifier(specifier).build()
            val listener = object : ConnectivityManager.NetworkCallback() {
                override fun onAvailable(network: Network) {
                    if (callback !== this) return
                    if (manager.bindProcessToNetwork(network)) {
                        bound = network
                        status("connected")
                    } else {
                        release()
                        status("failed")
                    }
                }
                override fun onLost(network: Network) {
                    if (callback !== this || network != bound) return
                    manager.bindProcessToNetwork(null)
                    bound = null
                    // Keep the active request. Android can satisfy it again on return.
                    status("reconnecting")
                }
                override fun onUnavailable() {
                    if (callback !== this) return
                    release()
                    status("failed")
                }
            }
            callback = listener
            manager.requestNetwork(request, listener, main, 45000)
        } catch (_: RuntimeException) {
            release()
            status("failed")
        }
    }

    private fun release() {
        pending = null
        val old = callback
        callback = null
        if (bound != null) manager.bindProcessToNetwork(null)
        bound = null
        if (old != null) runCatching { manager.unregisterNetworkCallback(old) }
    }

    fun dispose() {
        release()
        status("idle")
        channel.setMethodCallHandler(null)
    }
}
