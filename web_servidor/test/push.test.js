import test from 'node:test';
import assert from 'node:assert/strict';
import { createPublicKey, createVerify, generateKeyPairSync } from 'node:crypto';
import * as relatorio from '../api/push/relatorio.js';
import { pedido } from './auxiliar.js';

const SEGREDO = 'S'.repeat(43);
const NOME = 'relatorio-abertura-2026-11-28.json';
const { privateKey, publicKey } = generateKeyPairSync('rsa', {
  modulusLength: 2048,
  privateKeyEncoding: { type: 'pkcs8', format: 'pem' },
  publicKeyEncoding: { type: 'spki', format: 'pem' },
});
const conta = { project_id: 'proj-teste', client_email: 'push@proj-teste.iam.gserviceaccount.com', private_key: privateKey };
const contaB64 = Buffer.from(JSON.stringify(conta)).toString('base64');
const envOk = { PUSH_SEGREDO: SEGREDO, FIREBASE_CONTA_SERVICO_B64: contaB64 };

/** fetch falso que responde ao token e ao envio, guardando as chamadas. */
function fetchFcm({ envio = 200, token = 200, expiraEm = 3600 } = {}) {
  const chamadas = [];
  const f = async (url, opcoes = {}) => {
    chamadas.push({ url: String(url), ...opcoes });
    const cab = { 'content-type': 'application/json' };
    if (String(url).startsWith('https://oauth2.googleapis.com/token')) {
      return new Response(JSON.stringify({ access_token: 'tk' + chamadas.length, expires_in: expiraEm }), { status: token, headers: cab });
    }
    return new Response(envio === 200 ? '{"name":"x"}' : '{"error":"x"}', { status: envio, headers: cab });
  };
  f.chamadas = chamadas;
  return f;
}

function montar({ env = envOk, f = fetchFcm(), agora = () => 1_000_000 } = {}) {
  return { f, rota: relatorio.criar({ fetch: f, env, agora }) };
}

const enviar = (rota, { corpo = JSON.stringify({ nome: NOME }), auth = `Bearer ${SEGREDO}`, ip, tipo = 'application/json' } = {}) =>
  rota.POST(pedido('/api/push/relatorio', {
    metodo: 'POST', origem: null, tipo, corpo, ip,
    cabecalhos: auth ? { authorization: auth } : {},
  }));

const autorizacao = (c) => c.headers.authorization ?? c.headers.Authorization;

test('GET -> 405', async () => {
  const { rota } = montar();
  const r = await rota.GET(pedido('/api/push/relatorio', { origem: null }));
  assert.equal(r.status, 405);
  assert.equal(r.headers.get('cache-control'), 'no-store');
});

test('sem Authorization, segredo errado e de outro tamanho -> 401 sem chamar fetch', async () => {
  for (const auth of [null, 'Bearer ' + 'x'.repeat(43), 'Bearer curto', `Bearer ${SEGREDO}extra`, SEGREDO]) {
    const { rota, f } = montar();
    const r = await enviar(rota, { auth });
    assert.equal(r.status, 401, String(auth));
    assert.deepEqual(await r.json(), { erro: 'segredo' });
    assert.equal(f.chamadas.length, 0);
  }
});

test('nomes e corpos inválidos -> 400', async () => {
  const corpos = [
    JSON.stringify({ nome: '../x' }),
    JSON.stringify({ nome: 'relatorio-abertura-2026-02-30.json' }),
    JSON.stringify({ nome: 'relatorio-abertura-2026-11-28' }),
    JSON.stringify({ nome: 'relatorio-abertura-2026-11-28.json\n' }),
    JSON.stringify({ nome: NOME, extra: 1 }),
    JSON.stringify({ nome: 1 }),
    JSON.stringify({}),
    JSON.stringify([NOME]),
    'null',
    '{nao e json',
    JSON.stringify({ nome: NOME, lixo: 'a'.repeat(1100) }),
  ];
  for (const corpo of corpos) {
    const { rota, f } = montar();
    const r = await enviar(rota, { corpo });
    assert.equal(r.status, 400, corpo.slice(0, 60));
    assert.deepEqual(await r.json(), { erro: 'nome' });
    assert.equal(f.chamadas.length, 0);
  }
});

test('sem variáveis, PUSH_SEGREDO curto ou conta inválida -> 500', async () => {
  const envs = [
    {},
    { PUSH_SEGREDO: SEGREDO },
    { FIREBASE_CONTA_SERVICO_B64: contaB64 },
    { PUSH_SEGREDO: 'curto', FIREBASE_CONTA_SERVICO_B64: contaB64 },
    { PUSH_SEGREDO: SEGREDO, FIREBASE_CONTA_SERVICO_B64: 'não é base64 de json' },
    { PUSH_SEGREDO: SEGREDO, FIREBASE_CONTA_SERVICO_B64: Buffer.from('{"project_id":"x"}').toString('base64') },
  ];
  for (const env of envs) {
    const { rota, f } = montar({ env });
    const r = await enviar(rota, { auth: `Bearer ${SEGREDO}` });
    assert.equal(r.status, 500, JSON.stringify(Object.keys(env)));
    assert.deepEqual(await r.json(), { erro: 'configuracao' });
    assert.equal(f.chamadas.length, 0);
  }
});

test('sucesso: 204, token e messages:send com o corpo exato do payload', async () => {
  const { rota, f } = montar();
  const r = await enviar(rota);
  assert.equal(r.status, 204);
  assert.equal(r.headers.get('cache-control'), 'no-store');
  assert.equal(f.chamadas.length, 2);

  const [tok, env] = f.chamadas;
  assert.equal(tok.url, 'https://oauth2.googleapis.com/token');
  assert.equal(tok.method, 'POST');
  const form = new URLSearchParams(tok.body);
  assert.equal(form.get('grant_type'), 'urn:ietf:params:oauth:grant-type:jwt-bearer');

  assert.equal(env.url, 'https://fcm.googleapis.com/v1/projects/proj-teste/messages:send');
  assert.equal(env.method, 'POST');
  assert.equal(autorizacao(env), 'Bearer tk1');
  assert.deepEqual(JSON.parse(env.body), {
    message: {
      topic: 'relatorios',
      data: { tipo: 'relatorio', v: '1', nome: NOME },
      android: { priority: 'HIGH', ttl: '86400s', collapse_key: 'relatorios-abertura' },
    },
  });
});

test('aceita o relatório de fechamento com o payload inalterado', async () => {
  const nome = 'relatorio-fechamento-2026-12-01.json';
  const { rota, f } = montar();
  const r = await enviar(rota, { corpo: JSON.stringify({ nome }) });
  assert.equal(r.status, 204);
  assert.deepEqual(JSON.parse(f.chamadas[1].body).message.data, { tipo: 'relatorio', v: '1', nome });
});

test('collapse_key por tipo, para o fechamento não descartar a abertura pendente', async () => {
  for (const [nome, chave] of [
    ['relatorio-abertura-2026-12-01.json', 'relatorios-abertura'],
    ['relatorio-fechamento-2026-12-01.json', 'relatorios-fechamento'],
  ]) {
    const { rota, f } = montar();
    await enviar(rota, { corpo: JSON.stringify({ nome }) });
    assert.equal(JSON.parse(f.chamadas[1].body).message.android.collapse_key, chave);
  }
});

test('recusa fechamento com data falsa, caixa errada, prefixo errado ou sem extensão', async () => {
  for (const nome of [
    'relatorio-fechamento-2026-02-30.json',
    'relatorio-Fechamento-2026-12-01.json',
    'relatorio-fechamentos-2026-12-01.json',
    'relatorio-fechamento-2026-12-01',
  ]) {
    const { rota, f } = montar();
    const r = await enviar(rota, { corpo: JSON.stringify({ nome }) });
    assert.equal(r.status, 400, nome);
    assert.deepEqual(await r.json(), { erro: 'nome' });
    assert.equal(f.chamadas.length, 0);
  }
});

test('JWT: assinatura RS256 e claims', async () => {
  const { rota, f } = montar({ agora: () => 1_700_000_000_000 });
  await enviar(rota);
  const jwt = new URLSearchParams(f.chamadas[0].body).get('assertion');
  const [cab, corpo, assinatura] = jwt.split('.');
  assert.deepEqual(JSON.parse(Buffer.from(cab, 'base64url')), { alg: 'RS256', typ: 'JWT' });
  const claims = JSON.parse(Buffer.from(corpo, 'base64url'));
  assert.equal(claims.iss, conta.client_email);
  assert.equal(claims.scope, 'https://www.googleapis.com/auth/firebase.messaging');
  assert.equal(claims.aud, 'https://oauth2.googleapis.com/token');
  assert.equal(claims.iat, 1_700_000_000);
  assert.equal(claims.exp - claims.iat, 3600);
  const v = createVerify('RSA-SHA256');
  v.update(`${cab}.${corpo}`);
  assert.ok(v.verify(createPublicKey(publicKey), Buffer.from(assinatura, 'base64url')));
});

test('segundo envio reaproveita o token; vencido é renovado', async () => {
  let agora = 1_000_000;
  const { rota, f } = montar({ agora: () => agora });
  await enviar(rota, { ip: '2.2.2.2' });
  await enviar(rota, { ip: '2.2.2.2' });
  assert.equal(f.chamadas.filter((c) => c.url.includes('oauth2')).length, 1);
  assert.equal(f.chamadas.filter((c) => c.url.includes('messages:send')).length, 2);

  agora += (3600 - 30) * 1000; // dentro dos 60 s de folga: renova
  await enviar(rota, { ip: '2.2.2.2' });
  assert.equal(f.chamadas.filter((c) => c.url.includes('oauth2')).length, 2);
  const envios = f.chamadas.filter((c) => c.url.includes('messages:send'));
  assert.equal(autorizacao(envios[2]), 'Bearer tk4');
});

test('FCM com 4xx/5xx ou token falho -> 502 sem vazar o segredo', async () => {
  for (const opcoes of [{ envio: 400 }, { envio: 503 }, { token: 401 }]) {
    const { rota } = montar({ f: fetchFcm(opcoes) });
    const r = await enviar(rota);
    assert.equal(r.status, 502);
    assert.deepEqual(await r.json(), { erro: 'fcm' });
    assert.equal(r.headers.get('cache-control'), 'no-store');
    assert.ok(!JSON.stringify(Object.fromEntries(r.headers)).includes(SEGREDO));
  }
});

test('falha de rede no FCM -> 502', async () => {
  const f = async () => { throw new Error('rede'); };
  const rota = relatorio.criar({ fetch: f, env: envOk, agora: () => 1 });
  const r = await enviar(rota);
  assert.equal(r.status, 502);
  assert.deepEqual(await r.json(), { erro: 'fcm' });
});

test('limite por IP -> 429 e respostas sem cache', async () => {
  const { rota } = montar();
  let ultimo;
  for (let i = 0; i < 31; i++) ultimo = await enviar(rota, { auth: null, ip: '9.9.9.9' });
  assert.equal(ultimo.status, 429);
  assert.equal(ultimo.headers.get('cache-control'), 'no-store');
});

test('401 no envio: descarta o token, troca de novo e reenvia uma vez', async () => {
  const chamadas = [];
  let enviosFeitos = 0;
  const f = async (url, opcoes = {}) => {
    chamadas.push({ url: String(url), ...opcoes });
    const cab = { 'content-type': 'application/json' };
    if (String(url).includes('oauth2')) {
      return new Response(JSON.stringify({ access_token: 'tk' + chamadas.length, expires_in: 3600 }), { status: 200, headers: cab });
    }
    enviosFeitos += 1;
    return new Response('{}', { status: enviosFeitos === 1 ? 401 : 200, headers: cab });
  };
  const rota = relatorio.criar({ fetch: f, env: envOk, agora: () => 1_000_000 });
  const r = await enviar(rota);
  assert.equal(r.status, 204);
  assert.equal(chamadas.filter((c) => c.url.includes('oauth2')).length, 2);
  const envios = chamadas.filter((c) => c.url.includes('messages:send'));
  assert.equal(envios.length, 2);
  assert.equal(autorizacao(envios[0]), 'Bearer tk1');
  assert.equal(autorizacao(envios[1]), 'Bearer tk3');
});

test('401 persistente: só uma nova tentativa, depois 502', async () => {
  const { rota, f } = montar({ f: fetchFcm({ envio: 403 }) });
  const r = await enviar(rota);
  assert.equal(r.status, 502);
  assert.equal(f.chamadas.filter((c) => c.url.includes('messages:send')).length, 2);
});

test('trocar a private_key invalida o token em cache', async () => {
  const f = fetchFcm();
  const dep = { fetch: f, env: envOk, agora: () => 1_000_000 };
  const rota = relatorio.criar(dep);
  await enviar(rota, { ip: '3.3.3.3' });
  const outra = generateKeyPairSync('rsa', { modulusLength: 2048, privateKeyEncoding: { type: 'pkcs8', format: 'pem' }, publicKeyEncoding: { type: 'spki', format: 'pem' } });
  dep.env = { ...envOk, FIREBASE_CONTA_SERVICO_B64: Buffer.from(JSON.stringify({ ...conta, private_key: outra.privateKey })).toString('base64') };
  await enviar(rota, { ip: '3.3.3.3' });
  assert.equal(f.chamadas.filter((c) => c.url.includes('oauth2')).length, 2);
});
