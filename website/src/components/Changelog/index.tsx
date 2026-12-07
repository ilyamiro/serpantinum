import type {ReactNode} from 'react';
import Layout from '@theme/Layout';
import Link from '@docusaurus/Link';
import clsx from 'clsx';
import type {ChangelogEntry, ChangelogRelease} from '@site/plugins/changelog';

import styles from './styles.module.css';

interface MinorGroup {
  minor: string;
  releases: ChangelogRelease[];
}

const TYPE_LABELS: Record<string, string> = {
  feat: 'Feature',
  fix: 'Fix',
  perf: 'Performance',
  style: 'Style',
  refactor: 'Refactor',
  docs: 'Docs',
  chore: 'Chore',
  build: 'Build',
  ci: 'CI',
  test: 'Test',
  revert: 'Revert',
  merge: 'Merge',
};

const REPO_URL = 'https://github.com/ilyamiro/serpantinum';

const TOKEN_PATTERN = /(`[^`]+`|#\d+)/g;

function groupByMinor(releases: ChangelogRelease[]): MinorGroup[] {
  const groups: MinorGroup[] = [];
  for (const release of releases) {
    const minor = release.version.split('.').slice(0, 2).join('.');
    const last = groups[groups.length - 1];
    if (last && last.minor === minor) {
      last.releases.push(release);
    } else {
      groups.push({minor, releases: [release]});
    }
  }
  return groups;
}

function plural(count: number, word: string): string {
  return `${count} ${word}${count === 1 ? '' : 's'}`;
}

function renderText(text: string, linkPullRequests: boolean): ReactNode[] {
  return text.split(TOKEN_PATTERN).map((part, index) => {
    if (part.startsWith('`') && part.endsWith('`') && part.length > 1) {
      return <code key={index}>{part.slice(1, -1)}</code>;
    }
    if (linkPullRequests && /^#\d+$/.test(part)) {
      return (
        <Link key={index} href={`${REPO_URL}/pull/${part.slice(1)}`}>
          {part}
        </Link>
      );
    }
    return part;
  });
}

function Entry({entry}: {entry: ChangelogEntry}): ReactNode {
  const label = entry.type ? TYPE_LABELS[entry.type] : undefined;
  const content = (
    <>
      {label && <span className={clsx(styles.badge, styles[`badge_${entry.type}`])}>{label}</span>}
      <span className={styles.entryText}>
        {entry.scope && <span className={styles.scope}>{entry.scope}</span>}
        {renderText(label ? entry.text : entry.type ? `${entry.type}: ${entry.text}` : entry.text, !entry.commit)}
      </span>
      {entry.commit && <span className={styles.hash}>{entry.commit.slice(0, 7)}</span>}
    </>
  );
  return (
    <li>
      {entry.commit ? (
        <Link className={clsx(styles.entry, styles.entryLink)} href={`${REPO_URL}/commit/${entry.commit}`}>
          {content}
        </Link>
      ) : (
        <div className={styles.entry}>{content}</div>
      )}
    </li>
  );
}

function Release({release, latest}: {release: ChangelogRelease; latest: boolean}): ReactNode {
  return (
    <section id={`v${release.version}`} className={styles.release}>
      <div className={styles.releaseHeader}>
        <h3 className={styles.version}>
          <a href={`#v${release.version}`}>{release.version}</a>
        </h3>
        {latest && <span className={styles.latest}>Latest</span>}
        <span className={styles.count}>{plural(release.entries.length, 'change')}</span>
      </div>
      <ul className={styles.entries}>
        {release.entries.map((entry, index) => (
          <Entry key={index} entry={entry} />
        ))}
      </ul>
    </section>
  );
}

export default function Changelog({releases}: {releases: ChangelogRelease[]}): ReactNode {
  const groups = groupByMinor(releases);
  const latest = releases[0]?.version;
  return (
    <Layout title="Changelog" description="Every Serpantinum release and what changed in it">
      <main className={styles.page}>
        <header className={styles.header}>
          <h1 className={styles.title}>Changelog</h1>
          <nav className={styles.versionIndex} aria-label="Releases">
            {groups.map((group) => (
              <div key={group.minor} className={styles.indexRow}>
                {group.releases.map((release) => (
                  <a
                    key={release.version}
                    href={`#v${release.version}`}
                    className={clsx(styles.chip, release.version === latest && styles.chipLatest)}>
                    {release.version}
                  </a>
                ))}
              </div>
            ))}
          </nav>
        </header>
        {groups.map((group) => (
          <div key={group.minor} id={`v${group.minor}`} className={styles.minorGroup}>
            <div className={styles.minorHeader}>
              <h2 className={styles.minorTitle}>{group.minor}</h2>
              <span className={styles.minorMeta}>{plural(group.releases.length, 'release')}</span>
            </div>
            {group.releases.map((release) => (
              <Release key={release.version} release={release} latest={release.version === latest} />
            ))}
          </div>
        ))}
      </main>
    </Layout>
  );
}
