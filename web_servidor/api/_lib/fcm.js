import { createSign } from 'node:crypto';

const ESCOPO = 'https://www.googleapis.com/auth/firebase.messaging';
const URL_TOKEN = 'https://oauth2.googleapis.com/token';
const FOLGA_MS = 60_000;

export class ErroConfiguracao extends Error {}
export class ErroFcm extends Error {}

const b64url = (dados) => Buffer.from(dados).toString('base64url');

/** Lê project_id, client_email e private_key de FIREBASE_CONTA_SERVICO_B64 (JSON em base64). */
export function lerContaServico(env) {
  const b64 = env?.FIREBASE_CONTA_SERVICO_B64;
  if (!b64) throw new ErroConfiguracao('conta ausente');
  let conta;
  try {
    conta = JSON.parse(Buffer.from(b64, 'base64').toString('utf8'));
  } catch {
    throw new ErroConfiguracao('conta ilegivel');
  }
  const { project_id: projectId, client_email: clientEmail, private_key: chave } = conta ?? {};
  if (![projectId, clientEmail, chave].every((v) => typeof v === 'string' && v)) {
    throw new ErroConfiguracao('conta incompleta');
  }
  return { projectId, clientEmail, chave };
}

/** JWT RS256 para trocar por token de acesso; `agora` em ms. */
export function assinarJwt(conta, agora) {
  const iat = Math.floor(agora / 1000);
  const cabecalho = b64url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const claims = b64url(JSON.stringify({
    iss: conta.clientEmail, scope: ESCOPO, aud: URL_TOKEN, iat, exp: iat + 3600,
  }));
  const assinador = createSign('RSA-SHA256');
  assinador.update(`${cabecalho}.${claims}`);
  try {
    return `${cabecalho}.${claims}.${assinador.sign(conta.chave).toString('base64url')}`;
  } catch {
    throw new ErroConfiguracao('chave invalida');
  }
}

const caches = new WeakMap();

/** Token de acesso do FCM, em cache na memória até `exp - 60 s`. */
export async function tokenAcesso(dep) {
  const conta = lerContaServico(dep.env);
  const agora = dep.agora();
  const guardado = caches.get(dep);
  if (guardado && guardado.email === conta.clientEmail && guardado.chave === conta.chave && agora < guardado.expira - FOLGA_MS) {
    return guardado.token;
  }
  const corpo = new URLSearchParams({
    grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
    assertion: assinarJwt(conta, agora),
  }).toString();
  const r = await dep.fetch(URL_TOKEN, {
    method: 'POST',
    headers: { 'content-type': 'application/x-www-form-urlencoded' },
    body: corpo,
  });
  if (!r.ok) {
    r.body?.cancel().catch(() => {});
    throw new ErroFcm(`token ${r.status}`);
  }
  const { access_token: token, expires_in: expiraEm } = await r.json();
  if (typeof token !== 'string' || !token) throw new ErroFcm('token vazio');
  const duracao = Number(expiraEm) > 0 ? Number(expiraEm) : 3600;
  caches.set(dep, { token, email: conta.clientEmail, chave: conta.chave, expira: agora + duracao * 1000 });
  return token;
}

/** Envia uma mensagem só de dados (HIGH, TTL 24 h) ao tópico (`colapso` = collapse_key, padrão o tópico); lança ErroFcm se falhar. */
export async function enviarTopico(dep, topico, data, colapso = topico) {
  const conta = lerContaServico(dep.env);
  const url = `https://fcm.googleapis.com/v1/projects/${encodeURIComponent(conta.projectId)}/messages:send`;
  const corpo = JSON.stringify({
    message: {
      topic: topico,
      data,
      android: { priority: 'HIGH', ttl: '86400s', collapse_key: colapso },
    },
  });
  for (let tentativa = 0; ; tentativa++) {
    const token = await tokenAcesso(dep);
    const r = await dep.fetch(url, {
      method: 'POST',
      headers: { 'content-type': 'application/json', authorization: `Bearer ${token}` },
      body: corpo,
    });
    r.body?.cancel().catch(() => {});
    if (r.ok) return;
    // Token recusado: descarta o cache e tenta uma vez com token novo.
    if ((r.status === 401 || r.status === 403) && tentativa === 0) {
      caches.delete(dep);
      continue;
    }
    throw new ErroFcm(`envio ${r.status}`);
  }
}
