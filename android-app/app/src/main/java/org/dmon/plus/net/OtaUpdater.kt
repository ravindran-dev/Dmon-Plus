// SPDX-License-Identifier: MIT
package org.dmon.plus.net

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.dmon.plus.BuildConfig
import org.json.JSONArray
import java.io.File
import java.net.HttpURLConnection
import java.net.URL

data class OtaReleaseInfo(
    val tag: String,
    val version: String,
    val assetName: String,
    val downloadUrl: String,
    val sizeBytes: Long,
    val notes: String,
)

data class OtaState(
    val currentVersion: String = BuildConfig.VERSION_NAME.substringBefore('-'),
    val checking: Boolean = false,
    val downloading: Boolean = false,
    val progress: Float = 0f,
    val available: OtaReleaseInfo? = null,
    val status: String = "Up to date",
)

object OtaUpdater {
    private const val RELEASES_URL = "https://api.github.com/repos/ravindran-dev/Dmon-Plus/releases?per_page=10"

    suspend fun checkLatest(currentVersion: String): Result<OtaReleaseInfo?> = withContext(Dispatchers.IO) {
        runCatching {
            val conn = (URL(RELEASES_URL).openConnection() as HttpURLConnection).apply {
                connectTimeout = 8_000
                readTimeout = 10_000
                setRequestProperty("Accept", "application/vnd.github+json")
                setRequestProperty("User-Agent", "DmonPlus-Android/${BuildConfig.VERSION_NAME}")
            }
            try {
                if (conn.responseCode !in 200..299) {
                    error("GitHub returned HTTP ${conn.responseCode}")
                }
                val arr = JSONArray(conn.inputStream.bufferedReader().readText())
                var best: OtaReleaseInfo? = null
                for (i in 0 until arr.length()) {
                    val rel = arr.getJSONObject(i)
                    if (rel.optBoolean("draft", false)) continue
                    val tag = rel.optString("tag_name")
                    val assets = rel.optJSONArray("assets") ?: continue
                    var apkUrl: String? = null
                    var apkName = ""
                    var apkSize = 0L
                    for (j in 0 until assets.length()) {
                        val asset = assets.getJSONObject(j)
                        val name = asset.optString("name")
                        if (name.endsWith(".apk", ignoreCase = true) && name.contains("dmon-plus", ignoreCase = true)) {
                            apkName = name
                            apkUrl = asset.optString("browser_download_url")
                            apkSize = asset.optLong("size", 0L)
                            break
                        }
                    }
                    if (apkUrl.isNullOrBlank()) continue
                    val ver = extractVersion(apkName, tag) ?: continue
                    if (compareVersions(ver, currentVersion) > 0) {
                        if (best == null || compareVersions(ver, best.version) > 0) {
                            best = OtaReleaseInfo(
                                tag = tag,
                                version = ver,
                                assetName = apkName,
                                downloadUrl = apkUrl,
                                sizeBytes = apkSize,
                                notes = rel.optString("body").take(300),
                            )
                        }
                    }
                }
                best
            } finally {
                conn.disconnect()
            }
        }
    }

    suspend fun downloadAndInstall(
        context: Context,
        release: OtaReleaseInfo,
        onProgress: (Float) -> Unit,
    ): Result<Unit> = withContext(Dispatchers.IO) {
        runCatching {
            val dir = File(context.cacheDir, "updates").apply { mkdirs() }
            dir.listFiles()?.forEach { if (it.name != release.assetName) it.delete() }
            val target = File(dir, release.assetName)

            val conn = (URL(release.downloadUrl).openConnection() as HttpURLConnection).apply {
                connectTimeout = 10_000
                readTimeout = 30_000
                instanceFollowRedirects = true
                setRequestProperty("User-Agent", "DmonPlus-Android/${BuildConfig.VERSION_NAME}")
            }
            try {
                if (conn.responseCode !in 200..299) {
                    error("Download failed (HTTP ${conn.responseCode})")
                }
                val total = if (conn.contentLengthLong > 0) conn.contentLengthLong else release.sizeBytes
                var done = 0L
                conn.inputStream.use { input ->
                    target.outputStream().use { output ->
                        val buf = ByteArray(64 * 1024)
                        while (true) {
                            val read = input.read(buf)
                            if (read <= 0) break
                            output.write(buf, 0, read)
                            done += read
                            if (total > 0) {
                                onProgress((done.toFloat() / total.toFloat()).coerceIn(0f, 1f))
                            }
                        }
                        output.flush()
                    }
                }
            } finally {
                conn.disconnect()
            }

            withContext(Dispatchers.Main) {
                launchInstaller(context, target)
            }
        }
    }

    private fun launchInstaller(context: Context, apkFile: File) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !context.packageManager.canRequestPackageInstalls()) {
            val permIntent = Intent(
                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                Uri.parse("package:${context.packageName}"),
            ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            context.startActivity(permIntent)
            return
        }
        val uri = FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", apkFile)
        val install = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        context.startActivity(install)
    }

    private fun extractVersion(assetName: String, tag: String): String? {
        val re = Regex("""(\d+\.\d+\.\d+)""")
        return re.find(assetName)?.groupValues?.get(1) ?: re.find(tag)?.groupValues?.get(1)
    }

    private fun compareVersions(a: String, b: String): Int {
        val pa = a.split(".").map { it.toIntOrNull() ?: 0 }
        val pb = b.split(".").map { it.toIntOrNull() ?: 0 }
        val len = maxOf(pa.size, pb.size)
        for (i in 0 until len) {
            val d = (pa.getOrNull(i) ?: 0) - (pb.getOrNull(i) ?: 0)
            if (d != 0) return d
        }
        return 0
    }
}
