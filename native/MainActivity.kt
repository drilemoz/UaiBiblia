package br.com.uai.uai_biblia

import android.content.Intent
import android.content.pm.PackageManager
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.KeyStore
import java.security.MessageDigest
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

class MainActivity : FlutterActivity() {
    private var player: MediaPlayer? = null
    private var audioState = "idle"
    private var audioError = ""
    private val vault by lazy { getSharedPreferences("gemini_vault", MODE_PRIVATE) }
    private fun key(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (store.getKey("uai_gemini_v1", null) as? SecretKey)?.let { return it }
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").apply {
            init(KeyGenParameterSpec.Builder("uai_gemini_v1", KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).setKeySize(256).build())
        }.generateKey()
    }
    private fun saveSecret(value: String) {
        if (value.isBlank()) { check(vault.edit().remove("value").commit()); return }
        val cipher = Cipher.getInstance("AES/GCM/NoPadding").apply { init(Cipher.ENCRYPT_MODE, key()) }
        val data = cipher.doFinal(value.toByteArray(Charsets.UTF_8))
        check(vault.edit().putString("value", Base64.encodeToString(cipher.iv + data, Base64.NO_WRAP)).commit())
    }
    private fun readSecret(): String {
        val encoded = vault.getString("value", null) ?: return ""
        val data = Base64.decode(encoded, Base64.NO_WRAP)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding").apply {
            init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, data.copyOfRange(0, 12)))
        }
        return String(cipher.doFinal(data.copyOfRange(12, data.size)), Charsets.UTF_8)
    }
    private fun stopAudio() { player?.release(); player = null; audioState = "idle"; audioError = "" }
    @Suppress("DEPRECATION")
    private fun code(info: android.content.pm.PackageInfo): Long = if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong()
    @Suppress("DEPRECATION")
    private fun verifyUpdate(path: String, expected: Long?, digest: String?): File {
        val f = File(path).canonicalFile
        require(f.parentFile == File(filesDir, "updates").canonicalFile && f.name.endsWith(".apk"))
        val flag = if (Build.VERSION.SDK_INT >= 28) PackageManager.GET_SIGNING_CERTIFICATES else PackageManager.GET_SIGNATURES
        val current = packageManager.getPackageInfo(packageName, flag)
        val candidate = packageManager.getPackageArchiveInfo(f.path, flag) ?: error("APK inválido")
        require(candidate.packageName == packageName && code(candidate) > code(current)) { "Pacote ou versão incompatível" }
        val old = if (Build.VERSION.SDK_INT >= 28) current.signingInfo?.apkContentsSigners else current.signatures
        val next = if (Build.VERSION.SDK_INT >= 28) candidate.signingInfo?.apkContentsSigners else candidate.signatures
        require(old != null && next != null && old.isNotEmpty() && old.toSet() == next.toSet()) { "Assinatura incompatível" }
        require(expected == null || code(candidate) == expected) { "Versão do APK diferente da Release" }
        if (digest != null) {
            val md = MessageDigest.getInstance("SHA-256")
            f.inputStream().use { input ->
                val buffer = ByteArray(64 * 1024)
                while (true) { val n = input.read(buffer); if (n < 0) break; md.update(buffer, 0, n) }
            }
            val actual = "sha256:" + md.digest().joinToString("") { "%02x".format(it.toInt() and 0xff) }
            require(actual.equals(digest, ignoreCase = true)) { "Checksum SHA-256 incorreto" }
        }
        return f
    }
    private fun install(f: File): String {
        if (Build.VERSION.SDK_INT >= 26 && !packageManager.canRequestPackageInstalls()) {
            startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$packageName")))
            return "permission"
        }
        val uri = FileProvider.getUriForFile(this, "$packageName.updates", f)
        startActivity(Intent(Intent.ACTION_VIEW).setDataAndType(uri, "application/vnd.android.package-archive")
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION))
        return "installer"
    }
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "uai_biblia/native").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "getKey" -> result.success(readSecret())
                    "setKey" -> { saveSecret(call.argument<String>("value") ?: ""); result.success(null) }
                    "device" -> result.success(mapOf("code" to code(packageManager.getPackageInfo(packageName, 0)), "abis" to Build.SUPPORTED_ABIS.toList(), "version" to packageManager.getPackageInfo(packageName, 0).versionName))
                    "verifyUpdate", "install" -> {
                        val path = call.argument<String>("path")!!
                        val expected = call.argument<Number>("code")?.toLong()
                        val digest = call.argument<String>("digest")
                        Thread {
                            try {
                                val f = verifyUpdate(path, expected, digest)
                                runOnUiThread {
                                    try { result.success(if (call.method == "install") install(f) else null) }
                                    catch (e: Exception) { result.error("native", e.message, null) }
                                }
                            } catch (e: Exception) { runOnUiThread { result.error("native", e.message, null) } }
                        }.start()
                    }
                    "play" -> {
                        val f = File(call.argument<String>("path")!!).canonicalFile
                        require(f.parentFile == File(cacheDir, "audio").canonicalFile)
                        stopAudio()
                        val media = MediaPlayer(); player = media; audioState = "preparing"
                        media.setDataSource(f.path)
                        media.setOnPreparedListener { if (player === it) { it.start(); audioState = "playing" } }
                        media.setOnCompletionListener { if (player === it) { stopAudio(); audioState = "completed" } }
                        media.setOnErrorListener { mp, _, _ -> if (player === mp) { stopAudio(); audioState = "error"; audioError = "Não foi possível reproduzir o áudio." }; true }
                        media.prepareAsync(); result.success(null)
                    }
                    "audioState" -> {
                        val m = player
                        val available = audioState == "playing" || audioState == "paused"
                        result.success(mapOf("state" to audioState, "position" to (if (available) m?.currentPosition ?: 0 else 0), "duration" to (if (available) m?.duration ?: 0 else 0), "error" to audioError))
                    }
                    "pauseAudio" -> { if (audioState == "playing") { player?.pause(); audioState = "paused" }; result.success(null) }
                    "resumeAudio" -> { if (audioState == "paused") { player?.start(); audioState = "playing" }; result.success(null) }
                    "seekAudio" -> { if (audioState == "playing" || audioState == "paused") { val m = player; if (m != null) m.seekTo((call.argument<Int>("position") ?: 0).coerceIn(0, m.duration.coerceAtLeast(0))) }; result.success(null) }
                    "openAIStudio" -> {
                        val url = when (call.argument<String>("page")) {
                            "limits" -> "https://aistudio.google.com/rate-limit"
                            "billing" -> "https://aistudio.google.com/billing"
                            else -> "https://aistudio.google.com/apikey"
                        }
                        startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url))); result.success(null)
                    }
                    "shareAudio" -> {
                        val f = File(call.argument<String>("path")!!).canonicalFile
                        require(f.parentFile == File(cacheDir, "audio").canonicalFile && f.name.endsWith(".wav"))
                        val uri = FileProvider.getUriForFile(this, "$packageName.updates", f)
                        val intent = Intent(Intent.ACTION_SEND).setType("audio/wav").putExtra(Intent.EXTRA_STREAM, uri)
                            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        startActivity(Intent.createChooser(intent, "Compartilhar áudio")); result.success(null)
                    }
                    "stop" -> { stopAudio(); result.success(null) }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) { result.error("native", e.message ?: "Falha no Android", null) }
        }
    }
    override fun onDestroy() { stopAudio(); super.onDestroy() }
}
