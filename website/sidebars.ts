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
        'plugins/Getting-started',
        'plugins/Manifest',
        'plugins/Permissions',
        'plugins/SDK',
        'plugins/IPC',
        'plugins/Registry',
        'plugins/Publishing',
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
