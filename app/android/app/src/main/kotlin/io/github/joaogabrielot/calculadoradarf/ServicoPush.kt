package io.github.joaogabrielot.calculadoradarf

import android.os.Handler
import android.os.Looper
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage

/**
 * Recebe o push do relatório novo (só `data`, para rodar com o app fechado).
 * App visível: encaminha ao Dart, que lista a pasta e mostra a faixa. Senão,
 * filtra repetição e notifica.
 */
class ServicoPush : FirebaseMessagingService() {
    override fun onMessageReceived(mensagem: RemoteMessage) {
        val dados = mensagem.data
        if (dados["tipo"] != "relatorio" || dados["v"] != "1") return
        val nome = dados["nome"] ?: return
        val (ano, mes, dia) = PushRelatorios.dataDoNome(nome) ?: return
        val pasta = PushRelatorios.pastaDados(applicationContext)

        val canal = MainActivity.canal
        if (MainActivity.visivel && canal != null) {
            Handler(Looper.getMainLooper()).post { MainActivity.canal?.invokeMethod("relatorioNovo", nome) }
            if (pasta != null) PushRelatorios.gravarNotificado(pasta, nome)
            return
        }
        if (pasta != null && PushRelatorios.repetido(pasta, nome)) return
        // permissão negada: a faixa aparece quando o app listar a pasta
        if (!PushRelatorios.notificar(applicationContext, nome, ano, mes, dia)) return
        if (pasta != null) PushRelatorios.gravarNotificado(pasta, nome)
    }

    override fun onNewToken(token: String) {
        // tópico: o servidor não guarda tokens; a próxima listagem reafirma a inscrição
    }
}
