import ExecutionEnvironment from '@docusaurus/ExecutionEnvironment';

const HERO_ROUTES = new Set(['/', '/getting-started']);

let isHeroPage: boolean | null = null;
let isScrolled: boolean | null = null;

function syncScrolledState() {
  const nextScrolled = window.scrollY > 16;
  if (nextScrolled === isScrolled) return;
  isScrolled = nextScrolled;
  const root = document.documentElement;
  if (nextScrolled) {
    root.setAttribute('data-scrolled', 'true');
  } else {
    root.removeAttribute('data-scrolled');
  }
}

function syncChromeState() {
  const root = document.documentElement;
  const path = window.location.pathname.replace(/\/+$/, '') || '/';
  const nextHero = HERO_ROUTES.has(path);
  if (nextHero !== isHeroPage) {
    isHeroPage = nextHero;
    if (nextHero) {
      root.setAttribute('data-hero-page', 'true');
    } else {
      root.removeAttribute('data-hero-page');
    }
  }

  syncScrolledState();
}

if (ExecutionEnvironment.canUseDOM) {
  syncChromeState();

  requestAnimationFrame(() => {
    requestAnimationFrame(() => {
      document.documentElement.setAttribute('data-theme-ready', 'true');
    });
  });

  window.addEventListener('scroll', syncScrolledState, {passive: true});
}

export function onRouteDidUpdate() {
  if (ExecutionEnvironment.canUseDOM) {
    syncChromeState();
  }
}
