package io.github.joaogabrielot.calculadoradarf

import android.Manifest
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationChannelCompat
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import com.google.firebase.messaging.FirebaseMessaging
import org.json.JSONObject
import java.io.File

/**
 * Push do relatório novo (abertura ou fechamento): inscrição no tópico, filtro de repetição
 * e a notificação. A decisão de inscrever fica no Dart (EstadoApp).
 */
object PushRelatorios {
    const val TOPICO = "relatorios"
    const val CANAL = "relatorios"
    const val EXTRA = "relatorio"

    private const val PREFS = "push_relatorios"
    private const val CHAVE_PASTA = "pastaDados"
    private const val CHAVE_INSCRITO = "inscrito"

    private val padraoNome = Regex("""^relatorio-(abertura|fechamento)-(\d{4})-(\d{2})-(\d{2})\.json$""")

    fun acaoAbrir(contexto: Context) = "${contexto.packageName}.ABRIR_RELATORIO"

    /**
     * Entra no tópico (liga o auto-init, que o manifesto deixa desligado) ou
     * sai dele e apaga o token. [pronto] recebe null no sucesso; sem
     * `google-services.json` o FirebaseMessaging lança e [pronto] recebe o erro.
     */
    fun inscrever(contexto: Context, inscrito: Boolean, pastaDados: String?, pronto: (Exception?) -> Unit) {
        val prefs = contexto.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        if (!pastaDados.isNullOrEmpty()) prefs.edit().putString(CHAVE_PASTA, pastaDados).apply()
        val fcm = try {
            FirebaseMessaging.getInstance()
        } catch (e: Exception) {
            pronto(e)
            return
        }
        if (inscrito) {
            fcm.isAutoInitEnabled = true
            fcm.subscribeToTopic(TOPICO).addOnCompleteListener { tarefa ->
                if (tarefa.isSuccessful) prefs.edit().putBoolean(CHAVE_INSCRITO, true).apply()
                pronto(tarefa.exception)
            }
            return
        }
        fcm.isAutoInitEnabled = false
        // nunca se inscreveu: sair geraria um token só para apagá-lo
        if (!prefs.getBoolean(CHAVE_INSCRITO, false)) {
            pronto(null)
            return
        }
        fcm.unsubscribeFromTopic(TOPICO)
            .continueWithTask { fcm.deleteToken() }
            .addOnCompleteListener { tarefa ->
                if (tarefa.isSuccessful) prefs.edit().putBoolean(CHAVE_INSCRITO, false).apply()
                pronto(tarefa.exception)
            }
    }

    fun pastaDados(contexto: Context): String? =
        contexto.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(CHAVE_PASTA, null)

    /** Data e tipo do nome no padrão, com data real; senão null. */
    data class IdRelatorio(val ano: Int, val mes: Int, val dia: Int, val fechamento: Boolean)

    fun idDoNome(nome: String): IdRelatorio? {
        val m = padraoNome.matchEntire(nome) ?: return null
        val (tipo, a, mes, d) = m.destructured
        val ano = a.toInt()
        val numMes = mes.toInt()
        val dia = d.toInt()
        if (numMes !in 1..12 || dia < 1) return null
        val bissexto = (ano % 4 == 0 && ano % 100 != 0) || ano % 400 == 0
        val dias = intArrayOf(31, if (bissexto) 29 else 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31)
        return if (dia <= dias[numMes - 1]) IdRelatorio(ano, numMes, dia, tipo == "fechamento") else null
    }

    /**
     * `AAAA-MM-DD#0` (abertura) ou `AAAA-MM-DD#1` (fechamento); `""` para nome
     * fora do padrão. Compara dois nomes sem depender do prefixo: o texto do
     * nome não é a ordem do tempo entre tipos.
     */
    fun chaveOrdem(nome: String): String {
        val id = idDoNome(nome) ?: return ""
        fun dois(n: Int) = n.toString().padStart(2, '0')
        return "${id.ano.toString().padStart(4, '0')}-${dois(id.mes)}-${dois(id.dia)}#${if (id.fechamento) 1 else 0}"
    }

    /** Campo de texto de um JSON em `<pastaDados>/relatorios/`; ausente ou ilegível vale vazio. */
    private fun lerCampo(pasta: String, arquivo: String, campo: String): String = try {
        val f = File(pasta, "relatorios/$arquivo")
        if (!f.exists()) "" else {
            val j = JSONObject(f.readText())
            if (j.isNull(campo)) "" else j.optString(campo, "")
        }
    } catch (e: Exception) {
        ""
    }

    /** O nome já foi avisado pelo app (`indice.json`) ou notificado antes. */
    fun repetido(pasta: String, nome: String): Boolean =
        chaveOrdem(nome).let { chave ->
            chave <= chaveOrdem(lerCampo(pasta, "indice.json", "avisado")) ||
                chave <= chaveOrdem(lerCampo(pasta, "notificado.json", "ultimo"))
        }

    /**
     * Grava `notificado.json` em `.tmp` + rename, como `ArmazenamentoArquivos`;
     * um push atrasado de um relatório anterior não volta o `ultimo`.
     */
    fun gravarNotificado(pasta: String, nome: String) {
        if (chaveOrdem(nome) <= chaveOrdem(lerCampo(pasta, "notificado.json", "ultimo"))) return
        try {
            val f = File(pasta, "relatorios/notificado.json")
            f.parentFile?.mkdirs()
            val tmp = File(f.path + ".tmp")
            tmp.writeText(JSONObject().put("ultimo", nome).toString())
            if (!tmp.renameTo(f)) tmp.delete()
        } catch (e: Exception) {
            // sem o registro, um push repetido notificaria de novo; nada mais
        }
    }

    /** Mostra a notificação; false quando as notificações estão desligadas. */
    fun notificar(contexto: Context, nome: String, id: IdRelatorio): Boolean {
        val gerente = NotificationManagerCompat.from(contexto)
        if (!gerente.areNotificationsEnabled()) return false
        if (Build.VERSION.SDK_INT >= 33 &&
            ContextCompat.checkSelfPermission(contexto, Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) return false
        gerente.createNotificationChannel(
            NotificationChannelCompat.Builder(CANAL, NotificationManagerCompat.IMPORTANCE_DEFAULT)
                .setName("Relatórios")
                .setDescription("Aviso de relatório novo (abertura e fechamento)")
                .build()
        )
        // um id por dia e tipo: abertura e fechamento do mesmo dia convivem
        val idNotificacao = (id.ano * 10000 + id.mes * 100 + id.dia) * 10 + (if (id.fechamento) 1 else 0)
        val intent = Intent(contexto, MainActivity::class.java)
            .setAction(acaoAbrir(contexto))
            .putExtra(EXTRA, nome)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        val toque = PendingIntent.getActivity(
            contexto, idNotificacao, intent, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        fun dois(n: Int) = n.toString().padStart(2, '0')
        val data = "${dois(id.dia)}/${dois(id.mes)}/${id.ano}"
        val notificacao = NotificationCompat.Builder(contexto, CANAL)
            .setSmallIcon(R.drawable.ic_notificacao)
            .setContentTitle(if (id.fechamento) "Novo relatório de fechamento" else "Novo relatório de abertura")
            .setContentText("Relatório de $data. Toque para abrir.")
            .setContentIntent(toque)
            .setAutoCancel(true)
            .build()
        gerente.notify(idNotificacao, notificacao)
        return true
    }

    /** Nome do relatório de um toque na notificação, ou null. */
    fun relatorioDoIntent(contexto: Context, intent: Intent?): String? {
        if (intent == null || intent.action != acaoAbrir(contexto)) return null
        return intent.getStringExtra(EXTRA)?.takeIf { idDoNome(it) != null }
    }
}
