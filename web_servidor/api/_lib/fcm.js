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
  if (guardado && guardado.email === conta.clientEmail && agora < guardado.expira - FOLGA_MS) {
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
  if (!r.ok) throw new ErroFcm(`token ${r.status}`);
  const { access_token: token, expires_in: expiraEm } = await r.json();
  if (typeof token !== 'string' || !token) throw new ErroFcm('token vazio');
  const duracao = Number(expiraEm) > 0 ? Number(expiraEm) : 3600;
  caches.set(dep, { token, email: conta.clientEmail, expira: agora + duracao * 1000 });
  return token;
}

/** Envia uma mensagem só de dados (HIGH, TTL 24 h) ao tópico; lança ErroFcm se falhar. */
export async function enviarTopico(dep, topico, data) {
  const conta = lerContaServico(dep.env);
  const token = await tokenAcesso(dep);
  const r = await dep.fetch(`https://fcm.googleapis.com/v1/projects/${encodeURIComponent(conta.projectId)}/messages:send`, {
    method: 'POST',
    headers: { 'content-type': 'application/json', authorization: `Bearer ${token}` },
    body: JSON.stringify({
      message: {
        topic: topico,
        data,
        android: { priority: 'HIGH', ttl: '86400s', collapse_key: topico },
      },
    }),
  });
  r.body?.cancel().catch(() => {});
  if (!r.ok) throw new ErroFcm(`envio ${r.status}`);
}
