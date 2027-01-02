import {execFile} from 'child_process';
import fs from 'fs';
import path from 'path';
import {promisify} from 'util';
import type {LoadContext, Plugin} from '@docusaurus/types';

export interface ChangelogEntry {
  type: string | null;
  scope: string | null;
  text: string;
  commit: string | null;
}

export interface ChangelogRelease {
  version: string;
  entries: ChangelogEntry[];
}

export interface ChangelogPackage {
  id: string;
  label: string;
  path: string;
  repo: string;
}

interface PackageSource extends ChangelogPackage {
  remote: string | null;
}

interface Commit {
  hash: string;
  subject: string;
}

const MERGE_PATTERN = /^Merge\s+(.+)$/;
const ENTRY_PATTERN = /^([a-z]+)(?:\(([^)]*)\))?!?:\s*(.+)$/i;

function parseEntry(line: string, commit: string | null): ChangelogEntry {
  const merge = MERGE_PATTERN.exec(line);
  if (merge) {
    return {type: 'merge', scope: null, text: merge[1], commit};
  }
  const match = ENTRY_PATTERN.exec(line);
  if (!match) {
    return {type: null, scope: null, text: line, commit};
  }
  return {type: match[1].toLowerCase(), scope: match[2] || null, text: match[3], commit};
}

const PACKAGES: PackageSource[] = [
  {id: 'serpantinum', label: 'serpantinum', path: '/changelog', repo: 'https://github.com/ilyamiro/serpantinum', remote: null},
  {id: 'core', label: 'serpantinum-core', path: '/changelog/core', repo: 'https://github.com/ilyamiro/serpantinum-core', remote: 'serpantinum-core'},
  {id: 'audio', label: 'serpantinum-audio', path: '/changelog/audio', repo: 'https://github.com/ilyamiro/serpantinum-audio', remote: 'serpantinum-audio'},
  {id: 'gamma', label: 'serpantinum-gamma', path: '/changelog/gamma', repo: 'https://github.com/ilyamiro/serpantinum-gamma', remote: 'serpantinum-gamma'},
];

const GIT_ENV = {
  ...process.env,
  GIT_TERMINAL_PROMPT: '0',
  GIT_ASKPASS: 'true',
  SSH_ASKPASS: 'true',
  GCM_INTERACTIVE: 'never',
};

function git(args: string[], cwd: string): Promise<string> {
  return promisify(execFile)('git', args, {cwd, env: GIT_ENV, maxBuffer: 64 * 1024 * 1024}).then(
    ({stdout}) => stdout,
  );
}

async function syncRemote(cacheDir: string, source: PackageSource): Promise<string | null> {
  const dir = path.join(cacheDir, `${source.remote}.git`);
  try {
    if (fs.existsSync(dir)) {
      await git(['fetch', '--quiet', 'origin', '+refs/heads/*:refs/heads/*'], dir);
    } else {
      await fs.promises.mkdir(cacheDir, {recursive: true});
      await git(['clone', '--quiet', '--bare', '--filter=blob:none', `${source.repo}.git`, dir], cacheDir);
    }
    return dir;
  } catch {
    return fs.existsSync(dir) ? dir : null;
  }
}

async function readCommits(repoDir: string): Promise<Commit[]> {
  try {
    const stdout = await git(['log', '--format=%H%x1f%s', 'HEAD'], repoDir);
    return stdout
      .split('\n')
      .filter(Boolean)
      .map((line) => {
        const [hash, subject = ''] = line.split('\x1f');
        return {hash, subject: subject.trim()};
      });
  } catch {
    return [];
  }
}

function parseChangelog(source: string, commits: Commit[]): ChangelogRelease[] {
  const releases: ChangelogRelease[] = [];
  let cursor = 0;
  for (const raw of source.split('\n')) {
    const line = raw.trim();
    if (line.startsWith('### ')) {
      releases.push({version: line.slice(4).trim().replace(/^v/, ''), entries: []});
    } else if (line.startsWith('- ') && releases.length > 0) {
      const subject = line.slice(2).trim();
      let commit: string | null = null;
      for (let i = cursor; i < commits.length; i++) {
        if (commits[i].subject === subject) {
          commit = commits[i].hash;
          cursor = i + 1;
          break;
        }
      }
      releases[releases.length - 1].entries.push(parseEntry(subject, commit));
    }
  }
  return releases;
}

async function loadPackage(source: PackageSource, repoDir: string, cacheDir: string): Promise<ChangelogRelease[] | null> {
  if (!source.remote) {
    const [changelog, commits] = await Promise.all([
      fs.promises.readFile(path.join(repoDir, 'CHANGELOG.md'), 'utf8'),
      readCommits(repoDir),
    ]);
    return parseChangelog(changelog, commits);
  }
  const dir = await syncRemote(cacheDir, source);
  if (!dir) {
    return null;
  }
  try {
    const [changelog, commits] = await Promise.all([git(['show', 'HEAD:CHANGELOG.md'], dir), readCommits(dir)]);
    return parseChangelog(changelog, commits);
  } catch {
    return null;
  }
}

interface LoadedPackage {
  source: ChangelogPackage;
  releases: ChangelogRelease[];
}

export default function changelogPlugin(context: LoadContext): Plugin {
  const repoDir = path.resolve(context.siteDir, '..');
  const changelogPath = path.join(repoDir, 'CHANGELOG.md');
  const cacheDir = path.join(context.siteDir, 'node_modules', '.cache', 'serpantinum-changelog');
  return {
    name: 'serpantinum-changelog',
    getPathsToWatch() {
      return [changelogPath];
    },
    async loadContent() {
      const loaded = await Promise.all(
        PACKAGES.map(async ({remote, ...source}) => {
          const releases = await loadPackage({...source, remote}, repoDir, cacheDir);
          return releases ? {source, releases} : null;
        }),
      );
      return loaded.filter((entry): entry is LoadedPackage => entry !== null);
    },
    async contentLoaded({content, actions}) {
      const loaded = content as LoadedPackage[];
      const packages = loaded.map((entry) => entry.source);
      const packagesData = await actions.createData('changelog-packages.json', JSON.stringify(packages));
      for (const {source, releases} of loaded) {
        const releasesData = await actions.createData(`changelog-${source.id}.json`, JSON.stringify(releases));
        const packageData = await actions.createData(`changelog-${source.id}-package.json`, JSON.stringify(source));
        actions.addRoute({
          path: source.path,
          component: '@site/src/components/Changelog/index.tsx',
          modules: {releases: releasesData, packages: packagesData, current: packageData},
          exact: true,
        });
      }
    },
  };
}
