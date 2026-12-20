package com.iwaraflow.iwara_flow

import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    @Suppress("DEPRECATION")
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger,
            "com.iwaraflow.iwara_flow/app_updater").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "getAppVersion" -> {
                        val info = if (Build.VERSION.SDK_INT >= 33)
                            packageManager.getPackageInfo(packageName, PackageManager.PackageInfoFlags.of(0L))
                        else packageManager.getPackageInfo(packageName, 0)
                        val code = if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong()
                        result.success(mapOf("versionName" to (info.versionName ?: ""), "versionCode" to code,
                            "abi" to Build.SUPPORTED_ABIS.firstOrNull()))
                    }
                    "installApk" -> {
                        val file = File(requireNotNull(call.argument<String>("path")))
                        require(file.isFile)
                        val uri = FileProvider.getUriForFile(this, "$packageName.update_fileprovider", file)
                        if (Build.VERSION.SDK_INT >= 26 && !packageManager.canRequestPackageInstalls()) {
                            startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$packageName")))
                            result.success("needs_permission")
                        } else {
                            startActivity(Intent(Intent.ACTION_VIEW).apply {
                                setDataAndType(uri, "application/vnd.android.package-archive")
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
                            })
                            result.success("started")
                        }
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("updater", e.message, null)
            }
        }
    }
}
