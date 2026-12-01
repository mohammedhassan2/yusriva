(() => {
  const root = document.documentElement;
  let selection;
  try {
    selection = localStorage.getItem('yusriva-language');
    const theme = localStorage.getItem('yusriva-theme');
    if (theme === 'light' || theme === 'dark') root.dataset.theme = theme;
  } catch {}
  const specified = new URLSearchParams(location.search).has('lang');
  if (root.lang === 'en' && !specified &&
      (selection === 'ar' || (!selection && navigator.languages?.[0]?.toLowerCase().startsWith('ar')))) {
    location.replace(new URL('ar/', location.href));
  }
  document.addEventListener('DOMContentLoaded', () => {
    const changeLanguage = document.querySelector('[data-language]');
    changeLanguage?.addEventListener('click', () => {
      try { localStorage.setItem('yusriva-language', changeLanguage.dataset.language); } catch {}
    });
    const switchTheme = document.querySelector('[data-theme-toggle]');
    const dark = () => root.dataset.theme === 'dark' || (!root.dataset.theme && matchMedia('(prefers-color-scheme: dark)').matches);
    switchTheme?.setAttribute('aria-pressed', String(dark()));
    switchTheme?.addEventListener('click', () => {
      const theme = dark() ? 'light' : 'dark';
      root.dataset.theme = theme;
      switchTheme.setAttribute('aria-pressed', String(theme === 'dark'));
      try { localStorage.setItem('yusriva-theme', theme); } catch {}
    });
  });
})();

