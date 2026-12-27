import {useEffect, useRef, useState, type ReactNode} from 'react';
import {useLocation} from '@docusaurus/router';
import BrowserOnly from '@docusaurus/BrowserOnly';
import Head from '@docusaurus/Head';
import Link from '@docusaurus/Link';
import CodeBlock from '@theme/CodeBlock';
import Layout from '@theme/Layout';
import LoadFailed from '@site/src/components/Marketplace/LoadFailed';
import BookmarkIcon from '@site/src/components/Marketplace/BookmarkIcon';
import {
  kindsOf,
  ownerAvatar,
  ownerOf,
  PERMISSIONS,
  setBookmark,
  usePluginStats,
  useRegistry,
  webUrl,
  type Plugin,
} from '@site/src/components/Marketplace/registry';
import own from '@site/src/components/Marketplace/styles.module.css';
import {errorText, formatCount, usePresetsApi, useSession, type SessionState} from '@site/src/components/Presets/api';
import AuthBar from '@site/src/components/Presets/AuthBar';
import Comments from '@site/src/components/Presets/Comments';
import PresetImage from '@site/src/components/Presets/PresetImage';
import styles from '@site/src/components/Presets/styles.module.css';

function Details({plugin, session}: {plugin: Plugin; session: SessionState}): ReactNode {
  const base = usePresetsApi();
  const [hint, setHint] = useState(false);
  const hintTimer = useRef<ReturnType<typeof setTimeout> | null>(null);
  const [saved, setSaved] = useState<{on: boolean; count: number} | null>(null);
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState('');
  const stats = usePluginStats();
  const downloads = stats?.downloads;
  const bookmarked = session.signedIn && (saved?.on ?? session.me?.bookmarks?.includes(plugin.id) ?? false);
  const bookmarks = saved?.count ?? stats?.bookmarks?.[plugin.id] ?? 0;
  const count = downloads?.[plugin.id] ?? 0;
  const permissions = plugin.permissions ?? [];
  const homepage = webUrl(plugin.homepage);
  const owner = ownerOf(plugin);
  const source = `https://github.com/${plugin.repo}/tree/${plugin.commit}`;

  useEffect(
    () => () => {
      if (hintTimer.current) clearTimeout(hintTimer.current);
    },
    [],
  );

  const install = () => {
    setHint(false);
    if (hintTimer.current) clearTimeout(hintTimer.current);
    window.location.href = `serpantinum://plugin/${plugin.id}`;
    hintTimer.current = setTimeout(() => setHint(true), 1500);
  };

  const toggleBookmark = async () => {
    if (!session.signedIn) {
      session.signIn();
      return;
    }
    const on = !bookmarked;
    setBusy(true);
    setMessage('');
    setSaved({on, count: Math.max(0, bookmarks + (on ? 1 : -1))});
    try {
      setSaved({on, count: await setBookmark(base, plugin.id, on)});
    } catch (err) {
      setSaved(saved);
      setMessage(errorText(err));
    }
    setBusy(false);
  };

  return (
    <div className={own.layout}>
      <Head>
        <title>{`${plugin.name} | Serpantinum`}</title>
      </Head>
      <div className={styles.viewMain}>
        <div className={`${styles.previewFrame} ${own.preview}`}>
          {plugin.preview && <PresetImage src={plugin.preview} variant="detail" alt={`Preview of ${plugin.name}`} />}
        </div>
        <Comments
          base={base}
          id={plugin.id}
          mine={session.me?.login.toLowerCase() === owner.toLowerCase()}
          session={session}
        />
      </div>
      <div className={`${styles.side} ${own.side}`}>
        <div>
          <h1 className={styles.sideTitle}>{plugin.name}</h1>
          {plugin.description && <p className={styles.description}>{plugin.description}</p>}
        </div>
        <a href={`https://github.com/${owner}`} target="_blank" rel="noopener noreferrer" className={styles.authorLink}>
          <img
            src={ownerAvatar(owner, 48)}
            alt=""
            width={20}
            height={20}
            decoding="async"
            className={styles.avatar}
          />
          {plugin.authors?.join(', ') ?? owner}
        </a>
        <div className={styles.statRow}>
          <span>v{plugin.version}</span>
          {downloads && (
            <span>
              {formatCount(count)} {count === 1 ? 'install' : 'installs'}
            </span>
          )}
          {plugin.license && <span>{plugin.license}</span>}
        </div>
        <div className={styles.tagRow}>
          {kindsOf(plugin).map((kind) => (
            <span key={kind} className={styles.tag}>
              {kind}
            </span>
          ))}
        </div>
        <div className={styles.actions}>
          <button type="button" className={styles.buttonPrimary} onClick={install}>
            Install
          </button>
          <button
            type="button"
            className={`${styles.button} ${styles.likeButton} ${bookmarked ? styles.bookmarkActive : ''}`}
            aria-pressed={bookmarked}
            aria-label={bookmarked ? 'Remove bookmark' : 'Bookmark'}
            title={session.signedIn ? undefined : 'Sign in to bookmark this plugin'}
            disabled={busy || !session.ready}
            onClick={toggleBookmark}>
            <BookmarkIcon className={`${styles.heart} ${bookmarked ? styles.bookmarkOn : ''}`} />
            <span key={bookmarks} className={styles.likeCount}>
              {formatCount(bookmarks)}
            </span>
          </button>
          <a className={styles.button} href={source} target="_blank" rel="noopener noreferrer">
            Source
          </a>
          {homepage && !homepage.toLowerCase().startsWith(`https://github.com/${plugin.repo.toLowerCase()}`) && (
            <a className={styles.button} href={homepage} target="_blank" rel="noopener noreferrer">
              Homepage
            </a>
          )}
        </div>
        {message && <div className={styles.hint}>{message}</div>}
        {hint && (
          <div className={styles.hint}>
            Nothing happened, or your system said no app can open this link? Make sure Serpantinum is running and up to
            date, restart it, then try again. You can also use the command below.
          </div>
        )}
        <CodeBlock language="sh">{`serpantinum plugin install ${plugin.id}`}</CodeBlock>
        <div className={styles.panel}>
          <h2 className={styles.panelTitle}>What it asks for</h2>
          {permissions.length === 0 && <p className={own.permission}>Nothing</p>}
          {permissions.map((permission) => (
            <p key={permission} className={own.permission}>
              <strong>{PERMISSIONS[permission]?.[0] ?? permission}</strong>
              <span className={styles.meta}>{PERMISSIONS[permission]?.[1]}</span>
            </p>
          ))}
          <p className={`${styles.meta} ${own.note}`}>
            Plugins are not sandboxed. <Link to="/plugins/permissions">What permissions mean</Link>
          </p>
        </div>
        {(plugin.serpantinum || plugin.approvedAt) && (
          <div className={`${styles.panel} ${own.facts}`}>
            {plugin.serpantinum && (
              <p className={`${styles.meta} ${own.note}`}>Needs Serpantinum {plugin.serpantinum}</p>
            )}
            {plugin.approvedAt && (
              <p className={`${styles.meta} ${own.note}`}>
                Checked on {new Date(plugin.approvedAt).toLocaleDateString()} at commit {plugin.commit.slice(0, 7)}
              </p>
            )}
          </div>
        )}
        <p className={`${styles.meta} ${own.note}`}>
          <a
            href="https://github.com/ilyamiro/serpantinum-plugins/issues/new?template=report.yml"
            target="_blank"
            rel="noopener noreferrer">
            Report this plugin
          </a>
        </p>
      </div>
    </div>
  );
}

function View({session}: {session: SessionState}): ReactNode {
  const {registry, failed, retry} = useRegistry();
  const id = new URLSearchParams(useLocation().search).get('id');
  const plugin = registry?.plugins.find((entry) => entry.id === id);
  const revoked = registry?.revoked.find((entry) => entry.id === id);

  if (failed) return <LoadFailed retry={retry} />;
  if (!registry) {
    return (
      <div className={own.layout}>
        <div className={`${styles.skeleton} ${own.preview}`} />
        <div className={`${styles.side} ${own.side}`}>
          <div className={`${styles.skeleton} ${styles.lineSkeleton}`} />
          <div className={`${styles.skeleton} ${styles.blockSkeleton}`} />
        </div>
      </div>
    );
  }
  if (!plugin) {
    return (
      <div className={styles.state}>
        <p className={styles.stateTitle}>{revoked ? 'This plugin was removed' : 'Plugin not found'}</p>
        <p>{revoked ? revoked.reason : 'It is not in the marketplace.'}</p>
      </div>
    );
  }
  return <Details key={plugin.id} plugin={plugin} session={session} />;
}

function Content(): ReactNode {
  const session = useSession();
  return (
    <>
      <div className={styles.header}>
        <Link to={`/marketplace${sessionStorage.getItem('marketplace:search') ?? ''}`} className={styles.button}>
          <svg viewBox="0 0 24 24" className={styles.backIcon} aria-hidden="true">
            <path d="M19 12H5m0 0l6-6m-6 6l6 6" />
          </svg>
          All plugins
        </Link>
        <AuthBar session={session} showUpload={false} />
      </div>
      <View session={session} />
    </>
  );
}

export default function PluginViewPage(): ReactNode {
  return (
    <Layout title="Plugin" description="Install a Serpantinum plugin">
      <div className={`${styles.page} ${styles.pageWide}`}>
        <BrowserOnly>{() => <Content />}</BrowserOnly>
      </div>
    </Layout>
  );
}
