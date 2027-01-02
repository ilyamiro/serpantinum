import {themes as prismThemes} from 'prism-react-renderer';
import type {Config} from '@docusaurus/types';
import type * as Preset from '@docusaurus/preset-classic';
import changelogPlugin from './plugins/changelog';

const CF_BEACON_TOKEN = 'c2690c3444a34bc4aed5966aa3778e88';
const FONT_STYLESHEET_URL =
  'https://fonts.googleapis.com/css2?family=IBM+Plex+Mono:ital,wght@0,400;0,500;0,600;0,700;1,400&family=IBM+Plex+Sans:wght@400;500;600;700&display=swap';

const config: Config = {
  title: 'Serpantinum',
  tagline: 'A wayland shell built for you',
  favicon: 'favicon.ico',

  future: {
    v4: true,
  },

  url: 'https://serpantinum.dev',
  baseUrl: '/',
  trailingSlash: false,

  organizationName: 'ilyamiro',
  projectName: 'serpantinum',

  onBrokenLinks: 'throw',

  i18n: {
    defaultLocale: 'en',
    locales: ['en'],
  },

  customFields: {
    presetsApi:
      process.env.NODE_ENV === 'development'
        ? 'http://localhost:8787'
        : 'https://api.serpantinum.dev',
    pluginRegistry:
      process.env.PLUGIN_REGISTRY ?? 'https://raw.githubusercontent.com/ilyamiro/serpantinum-plugins/HEAD/registry.json',
  },

  plugins: [changelogPlugin],

  clientModules: [require.resolve('./src/clientModules/themeMotion.ts')],

  scripts: [
    {
      src: 'https://static.cloudflareinsights.com/beacon.min.js',
      defer: true,
      'data-cf-beacon': JSON.stringify({token: CF_BEACON_TOKEN, spa: true}),
    },
  ],

  headTags: [
    {
      tagName: 'link',
      attributes: {rel: 'preconnect', href: 'https://fonts.googleapis.com'},
    },
    {
      tagName: 'link',
      attributes: {rel: 'preconnect', href: 'https://fonts.gstatic.com', crossorigin: 'anonymous'},
    },
    {
      tagName: 'link',
      attributes: {
        rel: 'preload',
        as: 'style',
        href: FONT_STYLESHEET_URL,
      },
    },
    {
      tagName: 'link',
      attributes: {
        id: 'serpantinum-google-fonts',
        rel: 'stylesheet',
        href: FONT_STYLESHEET_URL,
        media: 'print',
      },
    },
    {
      tagName: 'script',
      attributes: {},
      innerHTML:
        "(function(){var l=document.getElementById('serpantinum-google-fonts');if(!l)return;var a=function(){l.media='all'};if(l.sheet){a()}else{l.addEventListener('load',a,{once:true})}})();",
    },
    {
      tagName: 'noscript',
      attributes: {},
      innerHTML: `<link rel="stylesheet" href="${FONT_STYLESHEET_URL}">`,
    },
    {
      tagName: 'link',
      attributes: {rel: 'icon', href: '/favicon-48.png', type: 'image/png', sizes: '48x48'},
    },
    {
      tagName: 'link',
      attributes: {rel: 'icon', href: '/favicon-192.png', type: 'image/png', sizes: '192x192'},
    },
    {
      tagName: 'link',
      attributes: {rel: 'apple-touch-icon', href: '/apple-touch-icon.png'},
    },
  ],

  themes: [
    [
      require.resolve('@easyops-cn/docusaurus-search-local'),
      {
        hashed: true,
        docsRouteBasePath: '/',
        docsDir: '../docs',
        indexBlog: false,
        searchBarShortcutHint: false,
        highlightSearchTermsOnTargetPage: false,
        explicitSearchResultPath: true,
      },
    ],
  ],

  presets: [
    [
      'classic',
      {
        docs: {
          sidebarPath: './sidebars.ts',
          routeBasePath: '/',
          path: '../docs',
          editUrl: 'https://github.com/ilyamiro/serpantinum/edit/master/docs/',
        },
        blog: false,
        theme: {
          customCss: ['./src/css/custom.css', './src/css/docs.css', './src/css/festive.css'],
        },
      } satisfies Preset.Options,
    ],
  ],

  themeConfig: {
    image: 'img/social-card.jpg',
    colorMode: {
      defaultMode: 'dark',
      respectPrefersColorScheme: false,
    },
    navbar: {
      title: 'Serpantinum',
      logo: {
        alt: 'Serpantinum Logo',
        src: 'img/logo-light.svg',
        srcDark: 'img/logo-dark.svg',
        width: 32,
        height: 32,
      },
      items: [
        {
          to: '/overview',
          label: 'Documentation',
          position: 'left',
        },
        {
          to: '/presets',
          label: 'Presets',
          position: 'left',
        },
        {
          to: '/marketplace',
          label: 'Plugins',
          position: 'left',
        },
        {
          to: '/changelog',
          label: 'Changelog',
          position: 'left',
          className: 'navbar-changelog-link',
        },
        {
          type: 'search',
          position: 'right',
        },
        {
          href: 'https://github.com/ilyamiro/serpantinum',
          label: 'GitHub',
          position: 'right',
          className: 'navbar-github-link',
          'aria-label': 'GitHub repository',
        },
        {
          href: 'https://www.reddit.com/r/serpantinum',
          label: 'Reddit',
          position: 'right',
          className: 'navbar-reddit-link',
          'aria-label': 'Reddit community',
        },
        {
          href: 'https://t.me/serpantinum_git',
          label: 'Telegram',
          position: 'right',
          className: 'navbar-telegram-link',
          'aria-label': 'Telegram channel',
        },
        {
          href: 'https://discord.gg/5MgShdKbSv',
          label: 'Discord',
          position: 'right',
          className: 'navbar-discord-link',
          'aria-label': 'Discord server',
        },
        {
          href: 'https://ko-fi.com/ilyamiro',
          label: 'Support',
          position: 'right',
          className: 'navbar-kofi-link',
          'aria-label': 'Support the creator on Ko-fi',
        },
      ],
    },
    footer: {
      style: 'dark',
      logo: {
        alt: 'Serpantinum Logo',
        src: 'img/logo-light.svg',
        srcDark: 'img/logo-dark.svg',
        width: 44,
        height: 44,
      },
      links: [
        {
          title: 'Docs',
          items: [
            {
              label: 'Overview',
              to: '/overview',
            },
            {
              label: 'Installation',
              to: '/installation',
            },
            {
              label: 'Variables',
              to: '/configure',
            },
          ],
        },
        {
          title: 'Community',
          items: [
            {
              label: 'Telegram',
              href: 'https://t.me/serpantinum_git',
            },
            {
              label: 'Discord',
              href: 'https://discord.gg/5MgShdKbSv',
            },
            {
              label: 'Support on Ko-fi',
              href: 'https://ko-fi.com/ilyamiro',
            },
            {
              label: 'GitHub',
              href: 'https://github.com/ilyamiro/serpantinum',
            },
          ],
        },
        {
          title: 'Creator',
          items: [
            {
              label: 'X (Twitter)',
              href: 'https://x.com/ilyamirox',
            },
            {
              label: 'Reddit',
              href: 'https://reddit.com/user/ilyamiro1',
            },
            {
              label: 'YouTube',
              href: 'https://youtube.com/@ilyamiro21',
            },
            {
              label: 'TikTok',
              href: 'https://tiktok.com/@ilyamiro.dev',
            },
          ],
        },
      ],
      copyright: `A desktop shell built for YOU. Copyright © ${new Date().getFullYear()} Serpantinum.`,
    },
    prism: {
      theme: prismThemes.github,
      darkTheme: prismThemes.dracula,
      additionalLanguages: ['bash', 'ini', 'json', 'lua', 'nix'],
    },
  } satisfies Preset.ThemeConfig,
};

export default config;
