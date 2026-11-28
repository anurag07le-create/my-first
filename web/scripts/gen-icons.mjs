// Generates PWA PNG icons from scripts/icon-source.svg using sharp.
import { readFileSync, mkdirSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
import sharp from 'sharp';

const here = dirname(fileURLToPath(import.meta.url));
const svg = readFileSync(join(here, 'icon-source.svg'));
const outDir = join(here, '..', 'public', 'icons');
mkdirSync(outDir, { recursive: true });

const jobs = [
  { file: 'icon-192.png', size: 192 },
  { file: 'icon-512.png', size: 512 },
  { file: 'icon-maskable-512.png', size: 512 },
];

for (const j of jobs) {
  await sharp(svg, { density: 384 }).resize(j.size, j.size).png().toFile(join(outDir, j.file));
  console.log('wrote', j.file);
}
