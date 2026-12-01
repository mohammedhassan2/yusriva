import {createHash} from 'node:crypto';
import {createReadStream} from 'node:fs';
import {readFile, stat, writeFile} from 'node:fs/promises';
import {join} from 'node:path';

const [repo, directory = 'build/official'] = process.argv.slice(2);
if (!/^[A-Za-z0-9-]+\/[A-Za-z0-9._-]+$/.test(repo ?? '')) {
  throw new Error('Usage: node tool/prepare_release.mjs owner/repo [artifact-directory]');
}
const pubspec = await readFile('pubspec.yaml', 'utf8');
const appVersion = /^version:\s*(\d+\.\d+\.\d+)\+\d+\s*$/m.exec(pubspec)?.[1];
if (!appVersion) throw new Error('The app version must include a numeric build number.');
const tagName = `v${appVersion}`;
const files = ['Yusriva-Android.apk', 'Yusriva-Windows-Setup.exe', 'Yusriva-Windows-Portable.zip'];
const sums = [];
const assets = [];
for (const name of [...files, 'SHA256SUMS.txt']) {
  const path = join(directory, name);
  if (name === 'SHA256SUMS.txt') {
    await writeFile(path, sums.map(([file, hash]) => `${hash}  ${file}\n`).join(''));
  }
  const info = await stat(path);
  if (!info.isFile() || info.size === 0) throw new Error(`Missing release asset ${name}`);
  if (name !== 'SHA256SUMS.txt') {
    const hash = createHash('sha256');
    for await (const chunk of createReadStream(path)) hash.update(chunk);
    sums.push([name, hash.digest('hex')]);
  }
  assets.push({name, size: info.size, url: `https://github.com/${repo}/releases/download/${tagName}/${name}`});
}
await writeFile(join(directory, 'release.json'), JSON.stringify({tagName, assets}, null, 2) + '\n');
console.log(`Prepared checksums and metadata for ${tagName}`);

