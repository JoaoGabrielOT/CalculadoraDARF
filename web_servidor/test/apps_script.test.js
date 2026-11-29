import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import vm from 'node:vm';

const caminho = new URL('../../ferramentas/apps_script/relatorios_push.gs', import.meta.url);
const ctx = vm.createContext({});
vm.runInContext(readFileSync(caminho, 'utf8'), ctx);
const novosRelatorios = (nomes, ultimo) => [...ctx.novosRelatorios(nomes, ultimo)];
const n = (d) => `relatorio-abertura-${d}.json`;

test('lista vazia', () => {
  assert.deepEqual(novosRelatorios([], n('2026-11-27')), []);
});

test('primeira execução (sem último) não envia nada', () => {
  assert.deepEqual(novosRelatorios([n('2026-11-27'), n('2026-11-28')], ''), []);
  assert.deepEqual(novosRelatorios([n('2026-11-27')], undefined), []);
  assert.deepEqual(novosRelatorios([n('2026-11-27')], null), []);
});

test('maiorNome devolve o maior nome válido ou vazio', () => {
  assert.equal(ctx.maiorNome([n('2026-11-27'), n('2026-11-28'), 'x.json']), n('2026-11-28'));
  assert.equal(ctx.maiorNome([]), '');
  assert.equal(ctx.maiorNome(['lixo']), '');
});

test('ignora nomes fora do padrão e datas inexistentes', () => {
  const nomes = [
    'relatorio-abertura-2026-11-29.json',
    'relatorio-abertura-2026-02-30.json',
    'relatorio-abertura-2026-13-01.json',
    'relatorio-abertura-2026-11-29.json.bak',
    'relatorio-abertura-2026-11-29',
    'outro-2026-11-29.json',
    '../relatorio-abertura-2026-11-29.json',
  ];
  assert.deepEqual(novosRelatorios(nomes, n('2026-11-28')), [n('2026-11-29')]);
});

test('só maiores que o último, em ordem crescente', () => {
  const nomes = [n('2026-12-02'), n('2026-11-28'), n('2026-11-30'), n('2026-11-27')];
  assert.deepEqual(novosRelatorios(nomes, n('2026-11-28')), [n('2026-11-30'), n('2026-12-02')]);
});

test('mesmo nome reescrito (igual ao último) não é novo; duplicados contam uma vez', () => {
  assert.deepEqual(novosRelatorios([n('2026-11-28')], n('2026-11-28')), []);
  assert.deepEqual(novosRelatorios([n('2026-11-29'), n('2026-11-29')], n('2026-11-28')), [n('2026-11-29')]);
});
