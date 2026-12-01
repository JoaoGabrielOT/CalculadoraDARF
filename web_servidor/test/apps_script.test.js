import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import vm from 'node:vm';

const caminho = new URL('../../ferramentas/apps_script/relatorios_push.gs', import.meta.url);
const ctx = vm.createContext({});
vm.runInContext(readFileSync(caminho, 'utf8'), ctx);
const novosRelatorios = (nomes, ultimos) => [...ctx.novosRelatorios(nomes, ultimos)];
const n = (tipo, d) => `relatorio-${tipo}-${d}.json`;
const A = (d) => n('abertura', d);
const F = (d) => n('fechamento', d);

test('lista vazia', () => {
  assert.deepEqual(novosRelatorios([], { abertura: A('2026-11-27'), fechamento: null }), []);
});

test('primeira execução (sem último) não envia nada', () => {
  const nomes = [A('2026-11-27'), A('2026-11-28'), F('2026-11-28')];
  assert.deepEqual(novosRelatorios(nomes, { abertura: null, fechamento: null }), []);
  assert.deepEqual(novosRelatorios(nomes, { abertura: '', fechamento: undefined }), []);
  assert.deepEqual(novosRelatorios(nomes, {}), []);
  assert.deepEqual(novosRelatorios(nomes, null), []);
});

test('tipoDoNome e nomeValido', () => {
  assert.equal(ctx.tipoDoNome(F('2026-12-01')), 'fechamento');
  assert.equal(ctx.tipoDoNome(A('2026-12-01')), 'abertura');
  assert.equal(ctx.tipoDoNome(F('2026-02-30')), null);
  assert.equal(ctx.tipoDoNome(null), null);
  assert.equal(ctx.nomeValido(F('2026-12-01')), true);
  assert.equal(ctx.nomeValido('relatorio-Fechamento-2026-12-01.json'), false);
});

test('chaveDoNome ordena por data e depois por tipo', () => {
  assert.equal(ctx.chaveDoNome(A('2026-12-02')), '2026-12-02#0');
  assert.equal(ctx.chaveDoNome(F('2026-12-01')), '2026-12-01#1');
  assert.equal(ctx.chaveDoNome('x'), '');
  assert.ok(ctx.chaveDoNome(A('2026-12-02')) > ctx.chaveDoNome(F('2026-12-01')));
  assert.ok(ctx.chaveDoNome(F('2026-12-01')) > ctx.chaveDoNome(A('2026-12-01')));
});

test('maiorNome devolve o maior nome válido do tipo ou vazio', () => {
  const nomes = [A('2026-11-27'), F('2026-12-01'), A('2026-12-02'), 'x.json'];
  assert.equal(ctx.maiorNome(nomes, 'abertura'), A('2026-12-02'));
  assert.equal(ctx.maiorNome(nomes, 'fechamento'), F('2026-12-01'));
  assert.equal(ctx.maiorNome([A('2026-12-01')], 'fechamento'), '');
  assert.equal(ctx.maiorNome([], 'abertura'), '');
  assert.equal(ctx.maiorNome(['lixo'], 'abertura'), '');
});

test('entre tipos: fechamento já avisado, chega a abertura do dia seguinte', () => {
  const ultimos = { abertura: A('2026-12-01'), fechamento: F('2026-12-01') };
  assert.deepEqual(novosRelatorios([F('2026-12-01'), A('2026-12-02')], ultimos), [A('2026-12-02')]);
});

test('os dois tipos saem juntos, em ordem de chave', () => {
  const ultimos = { abertura: A('2026-12-01'), fechamento: F('2026-11-30') };
  const nomes = [F('2026-12-02'), A('2026-12-02'), F('2026-12-01'), A('2026-12-01')];
  assert.deepEqual(novosRelatorios(nomes, ultimos), [F('2026-12-01'), A('2026-12-02'), F('2026-12-02')]);
});

test('o fechamento antigo do mesmo dia não vira novo por causa da abertura', () => {
  const ultimos = { abertura: A('2026-12-02'), fechamento: F('2026-12-01') };
  assert.deepEqual(novosRelatorios([A('2026-12-02'), F('2026-12-01')], ultimos), []);
});

test('tipo sem último não envia, o outro segue', () => {
  assert.deepEqual(novosRelatorios([F('2026-12-01')], { abertura: A('2026-11-30'), fechamento: null }), []);
  assert.deepEqual(
    novosRelatorios([F('2026-12-01'), A('2026-12-01')], { abertura: A('2026-11-30'), fechamento: null }),
    [A('2026-12-01')],
  );
});

test('ignora nomes fora do padrão, datas inexistentes e repetidos', () => {
  const ultimos = { abertura: A('2026-11-28'), fechamento: F('2026-11-28') };
  const nomes = [
    F('2026-11-29'),
    F('2026-11-29'),
    F('2026-02-30'),
    A('2026-13-01'),
    'relatorio-fechamento-2026-11-29.json.bak',
    'relatorio-fechamento-2026-11-29',
    'relatorio-Fechamento-2026-11-29.json',
    'outro-2026-11-29.json',
    '../relatorio-fechamento-2026-11-29.json',
  ];
  assert.deepEqual(novosRelatorios(nomes, ultimos), [F('2026-11-29')]);
});

test('só maiores que o último do tipo, em ordem crescente', () => {
  const nomes = [A('2026-12-02'), A('2026-11-28'), A('2026-11-30'), A('2026-11-27')];
  assert.deepEqual(
    novosRelatorios(nomes, { abertura: A('2026-11-28'), fechamento: F('2026-11-28') }),
    [A('2026-11-30'), A('2026-12-02')],
  );
});

test('mesmo nome reescrito (igual ao último) não é novo', () => {
  assert.deepEqual(novosRelatorios([A('2026-11-28')], { abertura: A('2026-11-28'), fechamento: null }), []);
});

test('propriedades e sentinelas por tipo', () => {
  assert.equal(ctx.propriedadeDoTipo('abertura'), 'ULTIMO_ABERTURA');
  assert.equal(ctx.propriedadeDoTipo('fechamento'), 'ULTIMO_FECHAMENTO');
  assert.equal(ctx.sentinela('abertura'), 'relatorio-abertura-0000-00-00.json');
  assert.equal(ctx.sentinela('fechamento'), 'relatorio-fechamento-0000-00-00.json');
  // a sentinela nunca é válida, mas todo nome real é maior que ela
  assert.ok(A('2026-01-01') > ctx.sentinela('abertura'));
});

test('lerUltimos migra ULTIMO_NOME para ULTIMO_ABERTURA', () => {
  const guardado = { ULTIMO_NOME: A('2026-11-30') };
  const props = {
    getProperty: (k) => guardado[k] ?? null,
    setProperty: (k, v) => { guardado[k] = v; },
  };
  const ultimos = ctx.lerUltimos(props);
  assert.equal(ultimos.abertura, A('2026-11-30'));
  assert.equal(ultimos.fechamento, null);
  assert.equal(guardado.ULTIMO_ABERTURA, A('2026-11-30'));
  // já migrado: não sobrescreve
  guardado.ULTIMO_ABERTURA = A('2026-12-01');
  assert.equal(ctx.lerUltimos(props).abertura, A('2026-12-01'));
});
