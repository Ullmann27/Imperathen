#!/usr/bin/env node
// Source identity only. Engine, APK, signer and device gates remain mandatory.
import { createHash } from 'node:crypto';
import { execFileSync } from 'node:child_process';
import { createReadStream, lstatSync, mkdirSync, readFileSync, readlinkSync, writeFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const REPOSITORY = 'Ullmann27/Imperathen';
const SHA1 = /^[0-9a-f]{40}$/;
const SHA256 = /^[0-9a-f]{64}$/;
const MODES = new Set(['100644', '100755', '120000']);
const LFS_HEADER = 'version https://git-lfs.github.com/spec/v1\n';

function requireValue(condition, message) {
  if (!condition) throw new Error(message);
}

function git(root, ...args) {
  return execFileSync('git', args, {
    cwd: root, encoding: 'utf8', maxBuffer: 64 * 1024 * 1024,
    stdio: ['ignore', 'pipe', 'pipe'],
  });
}

export function manifestDigest(files) {
  return createHash('sha256').update(JSON.stringify(files)).digest('hex');
}

export function validateReceipt(receipt, provider) {
  requireValue(receipt && receipt.schema_version === 1, 'Unsupported source receipt');
  requireValue(receipt.repository === REPOSITORY, 'Wrong repository');
  requireValue(['github', 'gitlab'].includes(provider) && receipt.provider === provider, 'Wrong provider');
  requireValue(SHA1.test(receipt.commit) && SHA1.test(receipt.tree), 'Full commit and tree IDs required');
  requireValue(receipt.release_approved === false, 'Source identity cannot approve a release');
  requireValue(Array.isArray(receipt.files) && receipt.files.length > 0, 'Complete file manifest required');
  let previous = null;
  for (const entry of receipt.files) {
    requireValue(entry && typeof entry.path === 'string' && entry.path.length > 0,
      'Invalid file path');
    requireValue(!entry.path.startsWith('/') && !entry.path.split('/').some(p => p === '..' || p === '.' || p === '')
      && !entry.path.includes('\\') && !entry.path.includes('\0'), 'Unsafe file path');
    requireValue(previous === null || previous < entry.path, 'Manifest paths must be unique and sorted');
    requireValue(MODES.has(entry.mode) && SHA256.test(entry.sha256), 'Invalid file mode or SHA256');
    requireValue(Number.isSafeInteger(entry.bytes) && entry.bytes >= 0, 'Invalid file size');
    previous = entry.path;
  }
  requireValue(receipt.file_count === receipt.files.length, 'Manifest count mismatch');
  requireValue(receipt.manifest_sha256 === manifestDigest(receipt.files), 'Manifest hash mismatch');
  return receipt;
}

export function compareReceipts(github, gitlab) {
  validateReceipt(github, 'github');
  validateReceipt(gitlab, 'gitlab');
  for (const field of ['commit', 'tree', 'file_count', 'manifest_sha256']) {
    requireValue(github[field] === gitlab[field], 'Platforms differ: ' + field);
  }
  // Do not equate successful source checks with build or gameplay acceptance.
  return { schema_version: 1, repository: REPOSITORY, source_identity_passed: true,
    commit: github.commit, tree: github.tree, manifest_sha256: github.manifest_sha256,
    release_approved: false };
}

async function fileRecord(root, path, mode) {
  requireValue(MODES.has(mode), 'Unsupported git entry (submodules need a reviewed recursive manifest): ' + path);
  const fullPath = resolve(root, path);
  requireValue(fullPath.startsWith(resolve(root) + '/'), 'File escaped checkout: ' + path);
  const stat = lstatSync(fullPath);
  if (mode === '120000') {
    requireValue(stat.isSymbolicLink(), 'Expected symbolic link: ' + path);
    const bytes = Buffer.from(readlinkSync(fullPath));
    return { path, mode, bytes: bytes.length, sha256: createHash('sha256').update(bytes).digest('hex') };
  }
  requireValue(stat.isFile() && !stat.isSymbolicLink(), 'Missing regular source file: ' + path);
  const hash = createHash('sha256');
  let header = Buffer.alloc(0);
  let size = 0;
  for await (const chunk of createReadStream(fullPath)) {
    if (header.length < 256) header = Buffer.concat([header, chunk.subarray(0, 256 - header.length)]);
    hash.update(chunk);
    size += chunk.length;
  }
  requireValue(!header.toString('utf8').startsWith(LFS_HEADER), 'Unhydrated Git LFS pointer: ' + path);
  requireValue(size === stat.size, 'Source changed during hashing: ' + path);
  return { path, mode, bytes: size, sha256: hash.digest('hex') };
}

export async function recordSource(root, provider, expectedCommit, environment = process.env) {
  requireValue(['github', 'gitlab'].includes(provider), 'Expected github or gitlab provider');
  requireValue(SHA1.test(expectedCommit), 'Expected an exact 40-character source commit');
  const commit = git(root, 'rev-parse', 'HEAD').trim();
  requireValue(commit === expectedCommit, 'Checkout differs from the requested source commit');
  requireValue(git(root, 'status', '--porcelain', '--untracked-files=no').trim() === '', 'Tracked source is dirty');
  requireValue(git(root, 'ls-files', '--others', '--exclude-standard', '--', 'prototype').trim() === '',
    'Untracked runtime inputs are present');
  const entries = git(root, 'ls-files', '--stage', '-z').split('\0').filter(Boolean).map(line => {
    const tab = line.indexOf('\t');
    requireValue(tab > 0, 'Invalid Git index record');
    const [mode, , stage] = line.slice(0, tab).split(' ');
    requireValue(stage === '0', 'Unmerged source entry');
    return { mode, path: line.slice(tab + 1) };
  }).sort((a, b) => a.path < b.path ? -1 : a.path > b.path ? 1 : 0);
  const files = [];
  for (const entry of entries) files.push(await fileRecord(root, entry.path, entry.mode));
  requireValue(git(root, 'status', '--porcelain', '--untracked-files=no').trim() === '', 'Source changed during hashing');
  requireValue(git(root, 'rev-parse', 'HEAD').trim() === commit, 'Revision changed during hashing');
  const receipt = { schema_version: 1, repository: REPOSITORY, provider, commit,
    tree: git(root, 'rev-parse', 'HEAD^{tree}').trim(), file_count: files.length,
    manifest_sha256: manifestDigest(files), files, release_approved: false,
    runtime: { node: process.version, platform: process.platform, architecture: process.arch,
      git: git(root, '--version').trim() },
    run: provider === 'github'
      ? { id: environment.GITHUB_RUN_ID || null, attempt: environment.GITHUB_RUN_ATTEMPT || null }
      : { id: environment.CI_PIPELINE_ID || null, job: environment.CI_JOB_ID || null },
  };
  return validateReceipt(receipt, provider);
}

async function main(args) {
  if (args[0] === 'record' && args.length === 4) {
    const root = git(process.cwd(), 'rev-parse', '--show-toplevel').trim();
    const result = await recordSource(root, args[1], args[2]);
    const output = resolve(args[3]);
    mkdirSync(dirname(output), { recursive: true });
    writeFileSync(output, JSON.stringify(result, null, 2) + '\n', { flag: 'wx' });
    console.log(JSON.stringify({ commit: result.commit, manifest_sha256: result.manifest_sha256,
      file_count: result.file_count, release_approved: false }));
  } else if (args[0] === 'compare' && args.length === 3) {
    const result = compareReceipts(JSON.parse(readFileSync(args[1], 'utf8')), JSON.parse(readFileSync(args[2], 'utf8')));
    console.log(JSON.stringify(result, null, 2));
  } else {
    throw new Error('Usage: source_identity.mjs record <github|gitlab> <commit> <new-output.json> | compare <github.json> <gitlab.json>');
  }
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  main(process.argv.slice(2)).catch(error => { console.error('SOURCE_IDENTITY_BLOCKED: ' + error.message); process.exitCode = 1; });
}
