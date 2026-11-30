import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { mkdtempSync, mkdirSync, readFileSync, rmSync, symlinkSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import test from 'node:test';
import { compareReceipts, manifestDigest, recordSource, validateReceipt } from './source_identity.mjs';

function git(root, ...args) {
  return execFileSync('git', args, { cwd: root, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] }).trim();
}

function fixture(t) {
  const root = mkdtempSync(join(tmpdir(), 'imperathen-source-contract-'));
  t.after(() => rmSync(root, { recursive: true, force: true }));
  git(root, 'init', '-q');
  git(root, 'config', 'user.name', 'Source contract fixture');
  git(root, 'config', 'user.email', 'source-contract@example.invalid');
  mkdirSync(join(root, 'prototype'));
  writeFileSync(join(root, '.gitignore'), 'artifacts/\n');
  writeFileSync(join(root, 'prototype', 'resource.glb'), Buffer.from([0, 1, 2, 255]));
  writeFileSync(join(root, 'prototype', 'project.godot'), 'config_version=5\n');
  git(root, 'add', '.');
  git(root, 'commit', '-qm', 'source fixture');
  return { root, sha: git(root, 'rev-parse', 'HEAD') };
}

test('two independent checkouts of one source produce identical manifests', async t => {
  const { root, sha } = fixture(t);
  const clone = mkdtempSync(join(tmpdir(), 'imperathen-source-clone-'));
  t.after(() => rmSync(clone, { recursive: true, force: true }));
  git(clone, 'clone', '-q', '--no-local', root, 'checkout');
  const a = await recordSource(root, 'github', sha, {});
  const b = await recordSource(join(clone, 'checkout'), 'gitlab', sha, {});
  assert.equal(compareReceipts(a, b).source_identity_passed, true);
  assert.equal(compareReceipts(a, b).release_approved, false);
  assert.equal(a.files.find(x => x.path.endsWith('.glb')).bytes, 4);
});

test('dirty tracked resource is rejected', async t => {
  const { root, sha } = fixture(t);
  writeFileSync(join(root, 'prototype', 'resource.glb'), 'changed');
  await assert.rejects(recordSource(root, 'github', sha), /dirty/);
});

test('untracked runtime resource is rejected', async t => {
  const { root, sha } = fixture(t);
  writeFileSync(join(root, 'prototype', 'orphan.gd'), 'extends Node\n');
  await assert.rejects(recordSource(root, 'github', sha), /Untracked/);
});

test('an exact source SHA is mandatory', async t => {
  const { root } = fixture(t);
  await assert.rejects(recordSource(root, 'github', 'main'), /exact/);
  await assert.rejects(recordSource(root, 'github', '0'.repeat(40)), /differs/);
});

test('committed LFS pointers cannot stand in for assets', async t => {
  const { root } = fixture(t);
  writeFileSync(join(root, 'prototype', 'resource.glb'), 'version https://git-lfs.github.com/spec/v1\noid sha256:' + 'a'.repeat(64) + '\nsize 4\n');
  git(root, 'add', '.'); git(root, 'commit', '-qm', 'pointer');
  await assert.rejects(recordSource(root, 'github', git(root, 'rev-parse', 'HEAD')), /Unhydrated/);
});

test('symlink contents are recorded without reading their target', async t => {
  const { root } = fixture(t);
  symlinkSync('/missing-private-target', join(root, 'reference'));
  git(root, 'add', '.'); git(root, 'commit', '-qm', 'symlink');
  const receipt = await recordSource(root, 'github', git(root, 'rev-parse', 'HEAD'), {});
  assert.equal(receipt.files.find(x => x.path === 'reference').mode, '120000');
});

test('different commits cannot be approved by equal file claims', async t => {
  const { root, sha } = fixture(t);
  const a = await recordSource(root, 'github', sha, {});
  const b = structuredClone(a); b.provider = 'gitlab'; b.commit = '0'.repeat(40);
  assert.throws(() => compareReceipts(a, b), /commit/);
});

test('edited, truncated and duplicated manifests fail validation', async t => {
  const { root, sha } = fixture(t);
  const a = await recordSource(root, 'github', sha, {});
  for (const mutate of [
    value => { value.files[0].sha256 = 'a'.repeat(64); },
    value => { value.files.pop(); },
    value => { value.files.push(value.files[0]); value.file_count++; value.manifest_sha256 = manifestDigest(value.files); },
    value => { value.release_approved = true; },
    value => { value.repository = 'unrelated/repository'; },
    value => { value.provider = 'gitlab'; },
  ]) {
    const bad = structuredClone(a); mutate(bad);
    assert.throws(() => validateReceipt(bad, 'github'));
  }
});

test('separate GitLab source change is rejected even with a rehashed manifest', async t => {
  const { root, sha } = fixture(t);
  const a = await recordSource(root, 'github', sha, {});
  const b = structuredClone(a); b.provider = 'gitlab';
  b.files[0].sha256 = 'b'.repeat(64); b.manifest_sha256 = manifestDigest(b.files);
  assert.throws(() => compareReceipts(a, b), /manifest_sha256/);
});

test('CLI compares files and refuses to overwrite an earlier receipt', async t => {
  const { root, sha } = fixture(t);
  const script = new URL('./source_identity.mjs', import.meta.url).pathname;
  const a = join(root, 'artifacts', 'github.json');
  const b = join(root, 'artifacts', 'gitlab.json');
  execFileSync(process.execPath, [script, 'record', 'github', sha, a], { cwd: root });
  execFileSync(process.execPath, [script, 'record', 'gitlab', sha, b], { cwd: root });
  assert.equal(JSON.parse(readFileSync(a, 'utf8')).commit, sha);
  const compared = execFileSync(process.execPath, [script, 'compare', a, b], { encoding: 'utf8' });
  assert.equal(JSON.parse(compared).source_identity_passed, true);
  assert.throws(() => execFileSync(process.execPath, [script, 'record', 'github', sha, a], { cwd: root, stdio: 'pipe' }));
});
