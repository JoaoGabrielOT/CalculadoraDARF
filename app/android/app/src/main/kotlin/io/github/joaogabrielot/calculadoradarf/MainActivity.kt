package io.github.joaogabrielot.calculadoradarf

import android.content.Intent
import android.os.Bundle
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        /** O app está em primeiro plano: o push vai ao Dart, sem notificação. */
        @Volatile
        var visivel = false

        /** Canal do engine vivo, para o `ServicoPush` encaminhar `relatorioNovo`. */
        @Volatile
        var canal: MethodChannel? = null
    }

    /** Relatório da notificação que abriu o app a frio; o Dart lê uma vez. */
    private var relatorioPartida: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // reaberto pelos recentes ou recriado, o intent antigo não vale de novo
        val doHistorico = (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0
        if (savedInstanceState == null && !doHistorico) {
            relatorioPartida = PushRelatorios.relatorioDoIntent(this, intent)
        }
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val novo = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "calculadoradarf/plataforma")
        novo.setMethodCallHandler { chamada, resultado ->
            when (chamada.method) {
                "instalarApk" -> try {
                    instalarApk(chamada.argument<String>("caminho")!!)
                    resultado.success(null)
                } catch (e: Exception) {
                    resultado.error("instalar_apk", e.message, null)
                }
                "inscreverRelatorios" -> PushRelatorios.inscrever(
                    applicationContext,
                    chamada.argument<Boolean>("inscrito") == true,
                    chamada.argument<String>("pastaDados"),
                ) { erro ->
                    if (erro == null) resultado.success(null) else resultado.error("push", erro.message, null)
                }
                "relatorioDaPartida" -> {
                    resultado.success(relatorioPartida)
                    relatorioPartida = null
                }
                else -> resultado.notImplemented()
            }
        }
        canal = novo
        meuCanal = novo
    }

    /** O canal desta instância: outra activity recriada pode já ter o seu no estático. */
    private var meuCanal: MethodChannel? = null

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        if (canal === meuCanal) canal = null
        meuCanal = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onStart() {
        super.onStart()
        visivel = true
    }

    override fun onStop() {
        visivel = false
        super.onStop()
    }

    /**
     * Toque na notificação de relatório com o app vivo. Se o Dart ainda não
     * ouve o canal (logo na partida), o nome fica para o `relatorioDaPartida`.
     */
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        val nome = PushRelatorios.relatorioDoIntent(this, intent) ?: return
        val vivo = canal
        if (vivo == null) {
            relatorioPartida = nome
            return
        }
        vivo.invokeMethod("tocouRelatorio", nome, object : MethodChannel.Result {
            override fun success(result: Any?) {}

            override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {
                relatorioPartida = nome
            }

            override fun notImplemented() {
                relatorioPartida = nome
            }
        })
    }

    /** Abre o instalador do Android para o APK baixado (android/main.py:80, instalar_apk). */
    private fun instalarApk(caminho: String) {
        val uri = FileProvider.getUriForFile(this, "$packageName.provider", File(caminho))
        val intent = Intent(Intent.ACTION_VIEW)
        intent.setDataAndType(uri, "application/vnd.android.package-archive")
        intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
        startActivity(intent)
    }
}
