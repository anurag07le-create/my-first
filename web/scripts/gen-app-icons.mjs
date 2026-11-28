// Generates all web icons from the real mobile app icon (public/icons/app-icon.png).
import sharp from 'sharp';
const src = 'public/icons/app-icon.png';
await sharp(src).resize(192, 192).png().toFile('public/icons/icon-192.png');
await sharp(src).resize(512, 512).png().toFile('public/icons/icon-512.png');
await sharp(src).resize(180, 180).png().toFile('public/icons/apple-touch-icon.png');
await sharp(src).resize(32, 32).png().toFile('public/favicon-32.png');
const inner = await sharp(src).resize(400, 400).png().toBuffer();
await sharp({ create: { width: 512, height: 512, channels: 4, background: { r: 91, g: 75, b: 228, alpha: 1 } } })
  .composite([{ input: inner, gravity: 'center' }])
  .png()
  .toFile('public/icons/icon-maskable-512.png');
console.log('icons generated from app-icon.png');
