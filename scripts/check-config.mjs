import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';

const root = process.cwd();
const configPath = path.join(root, 'public', 'config.js');
const envPath = path.join(root, '.env');

const PLACEHOLDER = /PROJECT_REF|REPLACE_ME|your-supabase|<[^>]+>/i;

function readConfig() {
  if (!fs.existsSync(configPath)) return null;
  const sandbox = { window: {} };
  vm.runInNewContext(fs.readFileSync(configPath, 'utf8'), sandbox);
  return sandbox.window.RBG_CONFIG || null;
}

function readEnv() {
  if (!fs.existsSync(envPath)) return {};
  const out = {};
  for (const line of fs.readFileSync(envPath, 'utf8').split(/\r?\n/)) {
    const match = line.match(/^\s*([A-Z0-9_]+)\s*=\s*(.*?)\s*$/);
    if (!match) continue;
    out[match[1]] = match[2].replace(/^(['"])(.*)\1$/, '$2');
  }
  return out;
}

function usable(value) {
  return Boolean(value) && !PLACEHOLDER.test(value) && value.length > 20;
}

function maskKey(value) {
  if (!value) return 'empty';
  return `${value.slice(0, 4)}… (${value.length} chars)`;
}

const config = readConfig();
const env = readEnv();
const url = config?.supabaseUrl || env.SUPABASE_URL || '';
const key = config?.supabasePublishableKey || env.SUPABASE_PUBLISHABLE_KEY || '';

const configOk = usable(config?.supabaseUrl) && usable(config?.supabasePublishableKey);
const envOk = usable(env.SUPABASE_URL) && usable(env.SUPABASE_PUBLISHABLE_KEY);
const frontendOk = configOk;
const apiOk = envOk;

console.log('Majujayafarm-Egg — preflight Supabase');
console.log(`  public/config.js: ${frontendOk ? 'OK' : 'belum dikonfigurasi / placeholder'}`);
console.log(`  .env: ${apiOk ? 'OK' : 'belum dikonfigurasi / placeholder'}`);

if (url) {
  try {
    console.log(`  URL host: ${new URL(url).host}`);
  } catch {
    console.log('  URL: format bukan URL valid');
  }
}
console.log(`  Key publik: ${maskKey(key)}`);

if (frontendOk && apiOk) {
  console.log('Status: siap untuk frontend + API Supabase.');
  process.exit(0);
}

console.log('');
console.log('Belum siap. Isi salah satu atau keduanya:');
console.log('  1. public/config.js dari public/config.js.example (frontend).');
console.log('  2. .env dari .env.example: SUPABASE_URL + SUPABASE_PUBLISHABLE_KEY (API Rust).');
console.log('Jangan commit file yang berisi key. Cek ulang: npm run check:config');
process.exit(1);