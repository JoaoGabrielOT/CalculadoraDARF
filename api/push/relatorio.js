import { createHash, timingSafeEqual } from 'node:crypto';
import { criarRota, depPadrao, json } from '../_lib/http.js';
import { enviarTopico, ErroConfiguracao, lerContaServico } from '../_lib/fcm.js';

const MAX_BYTES = 1024;
const NOME = /^relatorio-(abertura|fechamento)-(\d{4})-(\d{2})-(\d{2})\.json$/;
const SEM_CACHE = { 'cache-control': 'no-store' };

const resposta = (status, objeto) => json(status, objeto, SEM_CACHE);

const sha256 = (texto) => createHash('sha256').update(texto).digest();

/** true só para um nome com data real do calendário. */
function nomeValido(nome) {
  const m = typeof nome === 'string' ? NOME.exec(nome) : null;
  if (!m) return false;
  const [, , a, mes, d] = m.map(Number);
  const data = new Date(Date.UTC(a, mes - 1, d));
  return data.getUTCFullYear() === a && data.getUTCMonth() === mes - 1 && data.getUTCDate() === d;
}

export function criar(dep) {
  const rota = criarRota(
    {
      exigirOrigem: false,
      limite: 30,
      metodos: {
        POST: async (request) => {
          const segredo = dep.env?.PUSH_SEGREDO ?? '';
          try {
            if (segredo.length < 32) throw new ErroConfiguracao('segredo curto');
            lerContaServico(dep.env);
          } catch (e) {
            if (e instanceof ErroConfiguracao) return resposta(500, { erro: 'configuracao' });
            throw e;
          }

          const auth = request.headers.get('authorization') ?? '';
          const recebido = auth.startsWith('Bearer ') ? auth.slice(7) : '';
          if (!recebido || !timingSafeEqual(sha256(recebido), sha256(segredo))) {
            return resposta(401, { erro: 'segredo' });
          }

          if (Number(request.headers.get('content-length') ?? 0) > MAX_BYTES) {
            return resposta(400, { erro: 'nome' });
          }
          const texto = await request.text();
          if (Buffer.byteLength(texto) > MAX_BYTES) return resposta(400, { erro: 'nome' });
          let corpo;
          try {
            corpo = JSON.parse(texto);
          } catch {
            return resposta(400, { erro: 'nome' });
          }
          const chaves = corpo && typeof corpo === 'object' && !Array.isArray(corpo) ? Object.keys(corpo) : [];
          if (chaves.length !== 1 || chaves[0] !== 'nome' || !nomeValido(corpo.nome)) {
            return resposta(400, { erro: 'nome' });
          }

          try {
            await enviarTopico(dep, 'relatorios', { tipo: 'relatorio', v: '1', nome: corpo.nome }, `relatorios-${corpo.nome.startsWith('relatorio-fechamento-') ? 'fechamento' : 'abertura'}`);
          } catch (e) {
            if (e instanceof ErroConfiguracao) return resposta(500, { erro: 'configuracao' });
            return resposta(502, { erro: 'fcm' });
          }
          return new Response(null, { status: 204, headers: SEM_CACHE });
        },
      },
    },
    dep,
  );
  // Nenhuma resposta (nem 405 ou 429 da rota) pode ser guardada em cache.
  const semCache = (metodo) => async (request) => {
    const r = await metodo(request);
    r.headers.set('cache-control', 'no-store');
    return r;
  };
  return { GET: semCache(rota.GET), POST: semCache(rota.POST), OPTIONS: semCache(rota.OPTIONS) };
}

export const { GET, POST, OPTIONS } = criar(depPadrao);
