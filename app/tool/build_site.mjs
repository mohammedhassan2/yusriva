import {copyFile, mkdir, readFile, writeFile} from 'node:fs/promises';
import {copy} from '../site/content.mjs';

const [repository, metadataPath, destination = 'build/site', requestedBase] = process.argv.slice(2);
if (!/^[A-Za-z0-9-]+\/[A-Za-z0-9._-]+$/.test(repository ?? '') || !metadataPath) {
  throw new Error('Usage: node tool/build_site.mjs owner/repo release.json [output] [canonical-url]');
}
const [owner, name] = repository.split('/');
const github = `https://github.com/${repository}`;
const base = new URL(requestedBase || `https://${owner.toLowerCase()}.github.io/${name}/`);
if (base.protocol !== 'https:' || !base.pathname.endsWith('/')) throw new Error('Expected an HTTPS base URL ending in /');
const release = JSON.parse(await readFile(metadataPath, 'utf8'));
if (!/^v\d+\.\d+\.\d+$/.test(release.tagName)) throw new Error('Expected a stable release tag');
const names = ['Yusriva-Android.apk', 'Yusriva-Windows-Setup.exe', 'Yusriva-Windows-Portable.zip', 'SHA256SUMS.txt'];
const assets = names.map(name => {
  const item = release.assets.find(asset => asset.name === name);
  const url = item?.url ?? item?.browser_download_url;
  const expected = `${github}/releases/download/${release.tagName}/${name}`;
  if (url !== expected || !Number.isSafeInteger(item.size) || item.size < 1) {
    throw new Error(`Missing verified release metadata for ${name}`);
  }
  return {name, url, size: item.size};
});
const [android, windows, portable, checksums] = assets;
const href = path => new URL(path, base).href;
const escape = value => String(value).replace(/[&<>"']/g, character => ({
  '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;',
})[character]);
const size = (asset, t) => `${new Intl.NumberFormat('en-US', {maximumFractionDigits: 1}).format(asset.size / 1e6)} ${t.megabytes}`;
const link = (url, label, css = '') => `<a${css ? ` class="${css}"` : ''} href="${escape(url)}">${escape(label)}</a>`;
const social = href('assets/social.png');

function render(language, t) {
  const rtl = language === 'ar';
  const prefix = rtl ? '../' : './';
  const page = href(rtl ? 'ar/' : './');
  const schema = {
    '@context': 'https://schema.org',
    '@type': 'SoftwareApplication',
    name: 'Yusriva',
    description: t.description,
    url: page,
    image: social,
    applicationCategory: 'ProductivityApplication',
    operatingSystem: 'Android 7.0 or later, Windows 10 or later (x64)',
    softwareVersion: release.tagName.slice(1),
    downloadUrl: [android.url, windows.url],
    offers: {'@type': 'Offer', price: '0', priceCurrency: 'USD'},
    license: `${github}/blob/main/LICENSE`,
  };
  return `<!doctype html>
<html lang="${language}" dir="${rtl ? 'rtl' : 'ltr'}">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>${escape(t.title)}</title>
  <meta name="description" content="${escape(t.description)}">
  <link rel="canonical" href="${escape(page)}">
  <link rel="alternate" hreflang="en" href="${escape(href('./'))}">
  <link rel="alternate" hreflang="ar" href="${escape(href('ar/'))}">
  <link rel="alternate" hreflang="x-default" href="${escape(href('./'))}">
  <meta property="og:type" content="website">
  <meta property="og:site_name" content="Yusriva">
  <meta property="og:title" content="${escape(t.title)}">
  <meta property="og:description" content="${escape(t.description)}">
  <meta property="og:url" content="${escape(page)}">
  <meta property="og:image" content="${escape(social)}">
  <meta property="og:image:width" content="1200">
  <meta property="og:image:height" content="630">
  <meta property="og:image:alt" content="${escape(t.previewDesktop)}">
  <meta name="twitter:card" content="summary_large_image">
  <link rel="icon" href="${prefix}assets/logo.png" type="image/png">
  <script src="${prefix}preferences.js"></script>
  <link rel="stylesheet" href="${prefix}style.css">
  <script type="application/ld+json">${JSON.stringify(schema).replaceAll('<','\\u003c')}</script>
</head>
<body>
  <a href="#content" class="skip">${escape(t.skip)}</a>
  <header class="site-head">
    <div class="wrap site-nav">
      <a class="brand" href="./"><img src="${prefix}assets/logo.png" width="36" height="36" alt="">Yusriva</a>
      <nav><ul><li>${link('#how', t.navHow)}</li><li>${link('#privacy', t.navPrivacy)}</li><li>${link('#download', t.navDownload)}</li></ul></nav>
      <div class="tools">
        <a href="${rtl ? '../?lang=en' : './ar/'}" data-language="${rtl ? 'en' : 'ar'}" lang="${rtl ? 'en' : 'ar'}" aria-label="${escape(t.languageLabel)}">${escape(t.language)}</a>
        <button type="button" class="theme" data-theme-toggle aria-label="${escape(t.themeLabel)}" aria-pressed="false">◐</button>
      </div>
    </div>
  </header>
  <main id="content">
    <section class="hero">
      <div class="wrap hero-inner">
        <div>
          <h1>${escape(t.taglineA)}<br><strong>${escape(t.taglineB)}</strong></h1>
          <p>${escape(t.hero)}</p>
          <div class="actions">${link(android.url, t.android, 'button main')}${link(windows.url, t.windows, 'button')}</div>
          ${link(github, t.browse, 'text-link')}
        </div>
        <div class="stage">
          <div class="desktop"><img src="${prefix}assets/desktop.png" width="1200" height="680" alt="${escape(t.previewDesktop)}" fetchpriority="high"></div>
          <div class="phone"><img src="${prefix}assets/mobile.png" width="780" height="1560" alt="${escape(t.previewMobile)}"></div>
        </div>
      </div>
    </section>
    <section class="section how" id="how">
      <div class="wrap">
        <h2>${escape(t.how)}</h2>
        <div class="steps">${t.steps.map(([title, description]) => `<article><h3>${escape(title)}</h3><p>${escape(description)}</p></article>`).join('')}</div>
      </div>
    </section>
    <section class="section privacy" id="privacy">
      <div class="wrap">
        <h2>${escape(t.privacyTitle)}</h2>
        <div>
          <p>${escape(t.privacyBody)}</p>
          <p>${escape(t.privacyDetails)}</p>
          ${link(`${github}/blob/main/app/PRIVACY.md`, t.privacyLink)}
        </div>
      </div>
    </section>
    <section class="section" id="download">
      <div class="wrap">
        <span class="version">${escape(t.release)} <bdi>${release.tagName.slice(1)}</bdi></span>
        <h2>${escape(t.downloadTitle)}</h2>
        <div class="downloads">
          <article>
            <h3>Android</h3>
            <p>${escape(t.androidSystem)} · <bdi>${escape(size(android, t))}</bdi></p>
            <p>${escape(t.androidHow)}</p>
            ${link(android.url, t.android, 'button main')}
          </article>
          <article>
            <h3>Windows</h3>
            <p>${escape(t.windowsSystem)} · <bdi>${escape(size(windows, t))}</bdi></p>
            <p>${escape(t.windowsHow)}</p>
            <div class="actions">${link(windows.url, t.windows, 'button main')}${link(portable.url, `${t.prev} · ${size(portable, t)}`)}</div>
            <p>${escape(t.unsigned)}</p>
          </article>
        </div>
        <p class="meta">${link(checksums.url, t.checksums)}${link(`${github}/releases`, t.releases)}${link(github, t.source)}</p>
      </div>
    </section>
    <section class="section faq">
      <div class="wrap">
        <h2>${escape(t.faqTitle)}</h2>
        ${t.questions.map(([question, answer]) => `<details><summary>${escape(question)}</summary><p>${escape(answer)}</p></details>`).join('')}
      </div>
    </section>
  </main>
  <footer>
    <div class="wrap">
      <p><strong>Yusriva</strong> · ${escape(t.free)}</p>
      <div class="footer-links">${link(`${github}/issues/new/choose`, t.issues)}${link(`${github}/blob/main/.github/CONTRIBUTING.md`, t.contribute)}${link(github, t.source)}</div>
    </div>
  </footer>
</body>
</html>
`;
}

await mkdir(`${destination}/ar`, {recursive: true});
await mkdir(`${destination}/assets`, {recursive: true});
await Promise.all([
  writeFile(`${destination}/index.html`, render('en', copy.en)),
  writeFile(`${destination}/ar/index.html`, render('ar', copy.ar)),
  writeFile(`${destination}/robots.txt`, `User-agent: *\nAllow: /\nSitemap: ${href('sitemap.xml')}\n`),
  writeFile(`${destination}/sitemap.xml`, `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9"><url><loc>${href('./')}</loc></url><url><loc>${href('ar/')}</loc></url></urlset>\n`),
  writeFile(`${destination}/.nojekyll`, ''),
  ...['style.css', 'preferences.js', 'assets/logo.png', 'assets/social.png', 'assets/desktop.png', 'assets/mobile.png']
    .map(file => copyFile(`site/${file}`, `${destination}/${file}`)),
]);
console.log(`Yusriva ${release.tagName} · ${base.href}`);

