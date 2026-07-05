// CeyhanCAD uygulama ikonu üretici — harici bağımlılık gerektirmez.
// 1024x1024 PNG üretir: koyu zemin üzerinde turkuaz "C" halkası ve CAD artı imleci.
const zlib = require('zlib');
const fs = require('fs');
const path = require('path');

const S = 1024;
const px = Buffer.alloc(S * S * 4);

function put(x, y, r, g, b, a) {
  const i = (y * S + x) * 4;
  const na = a / 255;
  px[i] = Math.round(r * na + px[i] * (1 - na));
  px[i + 1] = Math.round(g * na + px[i + 1] * (1 - na));
  px[i + 2] = Math.round(b * na + px[i + 2] * (1 - na));
  px[i + 3] = Math.min(255, px[i + 3] + a);
}

const cx = S / 2, cy = S / 2;
const smooth = (edge, d) => Math.max(0, Math.min(1, (edge - d) * 0.5 + 0.5));

for (let y = 0; y < S; y++) {
  for (let x = 0; x < S; x++) {
    // Yuvarlatılmış kare zemin (iOS/macOS tarzı)
    const rad = 200;
    const qx = Math.max(Math.abs(x - cx) - (S / 2 - rad), 0);
    const qy = Math.max(Math.abs(y - cy) - (S / 2 - rad), 0);
    const dCorner = Math.sqrt(qx * qx + qy * qy) - rad;
    const bgA = smooth(0, dCorner);
    if (bgA <= 0) continue;

    // Zemin: dikey degrade (koyu lacivert)
    const t = y / S;
    const bg = [Math.round(13 + 8 * t), Math.round(20 + 14 * t), Math.round(35 + 24 * t)];
    put(x, y, bg[0], bg[1], bg[2], Math.round(255 * bgA));

    const dx = x - cx, dy = y - cy;
    const dist = Math.sqrt(dx * dx + dy * dy);

    // İnce grid çizgileri
    if ((x % 128 < 2 || y % 128 < 2) && dCorner < -8) {
      put(x, y, 56, 189, 248, Math.round(18 * bgA));
    }

    // "C" halkası: yarıçap 330, kalınlık 88, sağda 70 derecelik açıklık
    const ringD = Math.abs(dist - 330) - 44;
    let ang = Math.atan2(-dy, dx) * 180 / Math.PI; // -180..180, sağ = 0
    const inGap = Math.abs(ang) < 38;
    if (!inGap) {
      const a = smooth(0, ringD) * bgA;
      if (a > 0) {
        // halka boyunca hafif degrade
        const g = Math.abs(ang) / 180;
        put(x, y, Math.round(34 + 60 * g), Math.round(211 - 40 * g), Math.round(238 - 20 * g), Math.round(255 * a));
      }
    }

    // Artı imleç (crosshair) — merkezde
    const armLen = 190, armW = 16;
    const inH = Math.abs(dy) < armW && Math.abs(dx) < armLen;
    const inV = Math.abs(dx) < armW && Math.abs(dy) < armLen;
    if (inH || inV) {
      put(x, y, 248, 250, 252, Math.round(235 * bgA));
    }
    // Merkez kutucuk (pick box)
    const boxD = Math.max(Math.abs(dx), Math.abs(dy));
    if (boxD > 52 && boxD < 68 && Math.abs(dx) < 68 && Math.abs(dy) < 68) {
      put(x, y, 251, 191, 36, Math.round(255 * bgA));
    }
  }
}

// PNG kodlama
function crcTable() {
  const t = [];
  for (let n = 0; n < 256; n++) {
    let c = n;
    for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
    t[n] = c >>> 0;
  }
  return t;
}
const CRC = crcTable();
function crc32(buf) {
  let c = 0xffffffff;
  for (let i = 0; i < buf.length; i++) c = CRC[(c ^ buf[i]) & 0xff] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}
function chunk(type, data) {
  const len = Buffer.alloc(4);
  len.writeUInt32BE(data.length);
  const td = Buffer.concat([Buffer.from(type), data]);
  const crc = Buffer.alloc(4);
  crc.writeUInt32BE(crc32(td));
  return Buffer.concat([len, td, crc]);
}

const ihdr = Buffer.alloc(13);
ihdr.writeUInt32BE(S, 0);
ihdr.writeUInt32BE(S, 4);
ihdr[8] = 8;  // bit depth
ihdr[9] = 6;  // RGBA

const raw = Buffer.alloc(S * (S * 4 + 1));
for (let y = 0; y < S; y++) {
  raw[y * (S * 4 + 1)] = 0; // filtre yok
  px.copy(raw, y * (S * 4 + 1) + 1, y * S * 4, (y + 1) * S * 4);
}

const png = Buffer.concat([
  Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
  chunk('IHDR', ihdr),
  chunk('IDAT', zlib.deflateSync(raw, { level: 9 })),
  chunk('IEND', Buffer.alloc(0))
]);

const out = path.join(__dirname, '..', 'assets', 'icon', 'icon.png');
fs.mkdirSync(path.dirname(out), { recursive: true });
fs.writeFileSync(out, png);
console.log('İkon üretildi:', out, png.length, 'bayt');
