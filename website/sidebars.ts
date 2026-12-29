import type {SidebarsConfig} from '@docusaurus/plugin-content-docs';

const sidebars: SidebarsConfig = {
  tutorialSidebar: [
    'Overview',
    'installation/installation',
    {
      type: 'category',
      label: 'NixOS',
      collapsible: false,
      items: [
        'installation/nixos/flake',
        'installation/nixos/home-manager',
      ],
    },
    {
      type: 'category',
      label: 'Configure',
      collapsible: false,
      items: [
        'configure/Configure',
        {
          type: 'category',
          label: 'Compositors',
          collapsible: false,
          items: [
            'configure/compositors/hyprland',
            'configure/compositors/niri',
            'configure/compositors/sway',
            'configure/compositors/mango',
            'configure/compositors/umbriel',
          ],
        },
      ],
    },
    {
      type: 'category',
      label: 'Plugins',
      collapsible: false,
      items: [
        'plugins/Overview',
        'plugins/Using-plugins',
        'plugins/Commands',
        'plugins/Getting-started',
        {
          type: 'category',
          label: 'Building',
          items: [
            'plugins/Bar-modules',
            'plugins/Desktop-widgets',
            'plugins/Popups',
            'plugins/Windows',
            'plugins/Launcher',
            'plugins/Quick-actions',
            'plugins/Menu-buttons',
            {
              type: 'category',
              label: 'Window additions',
              items: [
                'plugins/Window-additions',
                'plugins/System-panel',
                'plugins/Volume-popup',
                'plugins/Network-popup',
                'plugins/Music-popup',
                'plugins/Wallpaper-picker',
                'plugins/Dock-and-desktop',
                'plugins/Screenshot-buttons',
                'plugins/On-screen-display',
              ],
            },
            'plugins/Settings',
            'plugins/Settings-tabs',
            'plugins/Settings-cards',
            'plugins/IPC',
          ],
        },
        {
          type: 'category',
          label: 'Reference',
          items: [
            'plugins/Manifest',
            'plugins/SDK',
            'plugins/Plugin-object',
            'plugins/Shell-state',
            'plugins/Permissions',
          ],
        },
        'plugins/Guidelines',
        'plugins/Publishing',
        'plugins/How-it-works',
        'plugins/Registry',
        'plugins/Troubleshooting',
      ],
    },
    {
      type: 'category',
      label: 'Components',
      collapsible: false,
      items: [
        'components/serpantinum-audio',
        'components/serpantinum-core',
        'components/serpantinum-gamma',
      ],
    },
    {
      type: 'category',
      label: 'CLI',
      collapsible: false,
      items: [
        'cli/client',
        'cli/daemon',
      ],
    },
    'telemetry',
    'FAQ',
  ],
};

export default sidebars;
