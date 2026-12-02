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
    private val backupExport = 4210
    private val backupImport = 4211
    private val backupLimit = 4 * 1024 * 1024
    private var backupResult: MethodChannel.Result? = null
    private var backupContent: ByteArray? = null
    @Suppress("DEPRECATION")
    private fun chooseBackup(export: Boolean, content: String?, name: String?, result: MethodChannel.Result) {
        check(backupResult == null) { "Outra operação de backup está ativa" }
        val bytes = if (export) (content ?: error("Backup ausente")).toByteArray(Charsets.UTF_8) else null
        require(bytes == null || bytes.size <= backupLimit) { "Backup excede 4 MiB" }
        val intent = Intent(if (export) Intent.ACTION_CREATE_DOCUMENT else Intent.ACTION_OPEN_DOCUMENT)
            .addCategory(Intent.CATEGORY_OPENABLE).setType(if (export) "application/json" else "*/*")
        if (export) intent.putExtra(Intent.EXTRA_TITLE, name ?: "UaiBiblia.json")
        backupResult = result
        backupContent = bytes
        try { startActivityForResult(intent, if (export) backupExport else backupImport) }
        catch (e: Exception) { backupResult = null; backupContent = null; throw e }
    }
    @Deprecated("Android document picker callback")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != backupExport && requestCode != backupImport) return
        val result = backupResult ?: return
        val content = backupContent
        backupContent = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            backupResult = null
            result.success(if (requestCode == backupExport) false else null)
            return
        }
        Thread {
            try {
                require(uri.scheme == "content") { "Documento inválido" }
                val value: Any = if (requestCode == backupExport) {
                    requireNotNull(contentResolver.openOutputStream(uri, "wt")).use { it.write(requireNotNull(content)); it.flush() }
                    true
                } else {
                    val out = java.io.ByteArrayOutputStream()
                    requireNotNull(contentResolver.openInputStream(uri)).use { input ->
                        val buffer = ByteArray(8192)
                        while (true) {
                            val n = input.read(buffer)
                            if (n < 0) break
                            require(out.size() + n <= backupLimit) { "Backup excede 4 MiB" }
                            out.write(buffer, 0, n)
                        }
                    }
                    Charsets.UTF_8.newDecoder().decode(java.nio.ByteBuffer.wrap(out.toByteArray())).toString()
                }
                runOnUiThread { backupResult = null; result.success(value) }
            } catch (e: Exception) {
                runOnUiThread { backupResult = null; result.error("backup", e.message, null) }
            }
        }.start()
    }
    private var player: MediaPlayer? = null
    private var audioState = "idle"
    private var audioDuration = 0
    private var audioPosition = 0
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
    private fun stopAudio() { player?.release(); player = null; audioState = "idle"; audioDuration = 0; audioPosition = 0 }
    private fun audioStatus(): Map<String, Any> {
        if (audioState == "playing" || audioState == "paused") {
            player?.let { audioPosition = it.currentPosition; audioDuration = it.duration }
        }
        return mapOf("state" to audioState, "duration" to audioDuration, "position" to audioPosition)
    }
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
                    "exportBackup" -> chooseBackup(true, call.argument<String>("content"), call.argument<String>("name"), result)
                    "importBackup" -> chooseBackup(false, null, null, result)
                    "getKey" -> result.success(readSecret())
                    "setKey" -> { saveSecret(call.argument<String>("value") ?: ""); result.success(null) }
                    "device" -> {
                        val info = packageManager.getPackageInfo(packageName, 0)
                        result.success(mapOf("code" to code(info), "abis" to Build.SUPPORTED_ABIS.toList(), "version" to info.versionName, "updated" to (info.lastUpdateTime > info.firstInstallTime)))
                    }
                    "openLink" -> {
                        val raw = call.argument<String>("url") ?: error("Link ausente")
                        val uri = Uri.parse(raw)
                        require((uri.scheme == "https" && !uri.host.isNullOrBlank() && uri.userInfo == null && uri.port == -1) || (uri.scheme == "mailto" && uri.schemeSpecificPart.matches(Regex("[A-Za-z0-9._%+\\-]+@[A-Za-z0-9.\\-]+\\.[A-Za-z]{2,}"))))
                        val action = if (uri.scheme == "mailto") Intent.ACTION_SENDTO else Intent.ACTION_VIEW
                        startActivity(Intent(action, uri)); result.success(null)
                    }
                    "shareText" -> {
                        val text = call.argument<String>("text") ?: error("Texto ausente")
                        require(text.length <= 32768)
                        startActivity(Intent.createChooser(Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, text), "Compartilhar")); result.success(null)
                    }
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
                        try {
                            media.setDataSource(f.path)
                            media.setOnPreparedListener {
                                if (player === it) {
                                    try { audioDuration = it.duration; it.start(); audioState = "playing" }
                                    catch (_: Exception) { stopAudio(); audioState = "error" }
                                }
                            }
                            media.setOnCompletionListener {
                                if (player === it) { audioPosition = audioDuration; audioState = "completed"; it.release(); player = null }
                            }
                            media.setOnErrorListener { mp, _, _ ->
                                if (player === mp) { stopAudio(); audioState = "error" }; true
                            }
                            media.prepareAsync(); result.success(null)
                        } catch (e: Exception) { stopAudio(); audioState = "error"; throw e }
                    }
                    "audioStatus" -> result.success(audioStatus())
                    "pauseAudio" -> { if (audioState == "playing") { player?.pause(); audioState = "paused" }; result.success(null) }
                    "resumeAudio" -> { if (audioState == "paused") { player?.start(); audioState = "playing" }; result.success(null) }
                    "seekAudio" -> {
                        if (audioState == "playing" || audioState == "paused") {
                            val position = (call.argument<Number>("position")?.toInt() ?: 0).coerceIn(0, audioDuration)
                            player?.seekTo(position); audioPosition = position
                        }
                        result.success(null)
                    }
                    "audioKey" -> {
                        val identity = call.argument<String>("identity") ?: error("Identidade ausente")
                        result.success(MessageDigest.getInstance("SHA-256").digest(identity.toByteArray(Charsets.UTF_8)).joinToString("") { "%02x".format(it.toInt() and 0xff) })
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
