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

async function readCommits(repoDir: string): Promise<Commit[]> {
  try {
    const {stdout} = await promisify(execFile)('git', ['log', '--format=%H%x1f%s'], {
      cwd: repoDir,
      maxBuffer: 64 * 1024 * 1024,
    });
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

export default function changelogPlugin(context: LoadContext): Plugin<unknown> {
  const repoDir = path.resolve(context.siteDir, '..');
  const changelogPath = path.join(repoDir, 'CHANGELOG.md');
  return {
    name: 'serpantinum-changelog',
    getPathsToWatch() {
      return [changelogPath];
    },
    async loadContent() {
      const [source, commits] = await Promise.all([
        fs.promises.readFile(changelogPath, 'utf8'),
        readCommits(repoDir),
      ]);
      return parseChangelog(source, commits);
    },
    async contentLoaded({content, actions}) {
      const data = await actions.createData('changelog.json', JSON.stringify(content));
      actions.addRoute({
        path: '/changelog',
        component: '@site/src/components/Changelog/index.tsx',
        modules: {releases: data},
        exact: true,
      });
    },
  };
}
