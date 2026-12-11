import fs from 'node:fs';
import path from 'node:path';

const root = process.cwd();
const url = process.env.SUPABASE_URL;
const key = process.env.SUPABASE_PUBLISHABLE_KEY;

if (!url || !key) {
  console.error('Supabase env belum lengkap: SUPABASE_URL dan SUPABASE_PUBLISHABLE_KEY wajib diisi.');
  process.exit(1);
}

const config = `window.RBG_CONFIG = {
  supabaseUrl: ${JSON.stringify(url)},
  supabasePublishableKey: ${JSON.stringify(key)}
};
`;

fs.writeFileSync(path.join(root, 'public', 'config.js'), config, 'utf8');
console.log('public/config.js dihasilkan dari environment Supabase.');