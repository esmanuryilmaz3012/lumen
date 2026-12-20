package org.lumen.lumen_sms_gateway

import android.Manifest
import android.app.Activity
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.telephony.SmsManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.atomic.AtomicInteger

/**
 * Lumen SMS gateway: hub'ın onaylı mesajlarını SmsManager ile gönderir (ADR-006, ADR-041).
 *
 * Kanal "lumen/sms":
 *  - hasPermission → Boolean
 *  - requestPermission → Boolean (kullanıcının yanıtı)
 *  - send {phone, text} → "sent" ya da hata kodu (generic_failure, no_service, radio_off,
 *    null_pdu, timeout, error_<n>). Çok parçalı mesajda tüm parçalar başarılıysa "sent".
 *
 * Üçüncü parti SMS eklentisi kullanılmaz; numara ve metin yalnızca bu çağrı süresince bellekte durur.
 */
class MainActivity : FlutterActivity() {
    private val channelName = "lumen/sms"
    private val permissionRequestCode = 4101
    private val sendTimeoutMs = 60_000L
    private val requestCodes = AtomicInteger(1)
    private val handler = Handler(Looper.getMainLooper())
    private var pendingPermission: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasPermission" -> result.success(hasSendPermission())
                    "requestPermission" -> requestSendPermission(result)
                    "send" -> {
                        val phone = call.argument<String>("phone")
                        val text = call.argument<String>("text")
                        if (phone.isNullOrBlank() || text.isNullOrEmpty()) {
                            result.success("invalid_message")
                        } else if (!hasSendPermission()) {
                            result.success("no_permission")
                        } else {
                            send(phone, text, result)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun hasSendPermission(): Boolean =
        checkSelfPermission(Manifest.permission.SEND_SMS) == PackageManager.PERMISSION_GRANTED

    private fun requestSendPermission(result: MethodChannel.Result) {
        if (hasSendPermission()) {
            result.success(true)
            return
        }
        pendingPermission?.success(false)
        pendingPermission = result
        requestPermissions(arrayOf(Manifest.permission.SEND_SMS), permissionRequestCode)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == permissionRequestCode) {
            pendingPermission?.success(
                grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED,
            )
            pendingPermission = null
        }
    }

    private fun smsManager(): SmsManager =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            getSystemService(SmsManager::class.java)
        } else {
            @Suppress("DEPRECATION")
            SmsManager.getDefault()
        }

    private fun send(phone: String, text: String, result: MethodChannel.Result) {
        val manager = smsManager()
        val parts = try {
            splitMessage(manager, text)
        } catch (e: Exception) {
            result.success("generic_failure")
            return
        }
        val action = "$packageName.SMS_SENT.${requestCodes.getAndIncrement()}"
        var remaining = parts.size
        var firstError: String? = null
        var finished = false

        lateinit var receiver: BroadcastReceiver
        lateinit var timeout: Runnable

        fun finish(outcome: String) {
            if (finished) return
            finished = true
            handler.removeCallbacks(timeout)
            try {
                unregisterReceiver(receiver)
            } catch (_: IllegalArgumentException) {
            }
            result.success(outcome)
        }

        receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                if (resultCode != Activity.RESULT_OK && firstError == null) {
                    firstError = errorCode(resultCode)
                }
                remaining -= 1
                if (remaining <= 0) finish(firstError ?: "sent")
            }
        }
        timeout = Runnable { finish("timeout") }

        val filter = IntentFilter(action)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(receiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            @Suppress("UnspecifiedRegisterReceiverFlag")
            registerReceiver(receiver, filter)
        }

        val sentIntents = ArrayList<PendingIntent>()
        for (i in parts.indices) {
            val intent = Intent(action).setPackage(packageName)
            sentIntents.add(
                PendingIntent.getBroadcast(
                    this,
                    requestCodes.getAndIncrement(),
                    intent,
                    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_ONE_SHOT,
                ),
            )
        }
        handler.postDelayed(timeout, sendTimeoutMs)
        try {
            if (parts.size > 1) {
                manager.sendMultipartTextMessage(phone, null, parts, sentIntents, null)
            } else {
                manager.sendTextMessage(phone, null, text, sentIntents[0], null)
            }
        } catch (e: Exception) {
            finish("generic_failure")
        }
    }

    /**
     * divideMessage, Unicode metinde EMS desteğini sorarken bazı sürümlerde READ_PHONE_STATE
     * ister (getGroupIdLevel1 → SecurityException). Telefon kimliğini okuyan bu izni istemek
     * yerine metni kendimiz böleriz: GSM-7 temel karakterlerse 160/153, değilse 70/67 birim.
     */
    private fun splitMessage(manager: SmsManager, text: String): ArrayList<String> =
        try {
            manager.divideMessage(text)
        } catch (e: SecurityException) {
            fallbackSplit(text)
        }

    private fun fallbackSplit(text: String): ArrayList<String> {
        val gsmExtras = "@£\$¥èéùìòÇØøÅåΔ_ΦΓΛΩΠΨΣΘΞÆæßÉ!\"#¤%&'()*+,-./:;<=>?¡ÄÖÑÜ§¿äöñüà\n\r"
        val gsm = text.all { c ->
            c in 'a'..'z' || c in 'A'..'Z' || c in '0'..'9' || c == ' ' || gsmExtras.indexOf(c) >= 0
        }
        val single = if (gsm) 160 else 70
        val multi = if (gsm) 153 else 67
        if (text.length <= single) return arrayListOf(text)
        val parts = ArrayList<String>()
        var start = 0
        while (start < text.length) {
            var end = minOf(start + multi, text.length)
            // Vekil çift (emoji vb.) iki parçaya bölünmez.
            if (end < text.length && Character.isHighSurrogate(text[end - 1])) end -= 1
            parts.add(text.substring(start, end))
            start = end
        }
        return parts
    }

    private fun errorCode(code: Int): String = when (code) {
        SmsManager.RESULT_ERROR_GENERIC_FAILURE -> "generic_failure"
        SmsManager.RESULT_ERROR_NO_SERVICE -> "no_service"
        SmsManager.RESULT_ERROR_NULL_PDU -> "null_pdu"
        SmsManager.RESULT_ERROR_RADIO_OFF -> "radio_off"
        else -> "error_$code"
    }
}
