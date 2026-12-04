import {useEffect, useLayoutEffect, useRef, useState, type CSSProperties, type ReactNode} from 'react';
import Layout from '@theme/Layout';
import BrowserOnly from '@docusaurus/BrowserOnly';
import Link from '@docusaurus/Link';
import {useLocation} from '@docusaurus/router';
import AuthBar from '@site/src/components/Presets/AuthBar';
import Comments from '@site/src/components/Presets/Comments';
import Modal from '@site/src/components/Presets/Modal';
import MoreFromAuthor from '@site/src/components/Presets/MoreFromAuthor';
import PreviewCarousel from '@site/src/components/Presets/PreviewCarousel';
import {
  apiFetch,
  errorText,
  formatCount,
  usePresetsApi,
  useSession,
  type PresetDetail,
} from '@site/src/components/Presets/api';
import styles from '@site/src/components/Presets/styles.module.css';

interface Canvas {
  width: number;
  height: number;
}

interface PresetInfo {
  palette: [string, string][];
  canvas: Canvas | null;
}

function validSize(value: unknown): number {
  const n = Number(value);
  return Number.isFinite(n) && n >= 320 && n <= 16384 ? Math.round(n) : 0;
}

function readCanvas(data: any): Canvas | null {
  for (const c of [data?.canvas, data?.snapshot]) {
    if (!c || typeof c !== 'object') continue;
    const width = validSize(c.width);
    const height = validSize(c.height);
    if (width && height) return {width, height};
  }
  return null;
}

function loadPresetInfo(url: string): Promise<PresetInfo> {
  return fetch(url)
    .then((response) => response.json())
    .then((data) => ({
      palette: data?.palette ? Object.entries(data.palette as Record<string, string>) : [],
      canvas: readCanvas(data),
    }))
    .catch(() => ({palette: [], canvas: null}));
}

function loadRatio(url: string): Promise<number> {
  const img = new Image();
  img.src = url;
  return img
    .decode()
    .then(() => (img.naturalWidth && img.naturalHeight ? img.naturalWidth / img.naturalHeight : 0))
    .catch(() => 0);
}

function View(): ReactNode {
  const base = usePresetsApi();
  const session = useSession();
  const {search} = useLocation();
  const id = new URLSearchParams(search).get('id') ?? '';
  const [preset, setPreset] = useState<PresetDetail | null>(null);
  const [palette, setPalette] = useState<[string, string][]>([]);
  const [canvas, setCanvas] = useState<Canvas | null>(null);
  const [ratio, setRatio] = useState(16 / 9);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [message, setMessage] = useState('');
  const [hint, setHint] = useState(false);
  const [dialog, setDialog] = useState<'report' | 'delete' | null>(null);
  const [reason, setReason] = useState('');
  const [busy, setBusy] = useState(false);
  const [burst, setBurst] = useState(0);
  const hintTimer = useRef<ReturnType<typeof setTimeout> | null>(null);

  const loadedId = useRef('');

  useEffect(() => {
    if (!session.ready) return undefined;
    if (!id) {
      setError('This preset was not found. It may have been removed.');
      setLoading(false);
      return undefined;
    }
    let cancelled = false;
    const firstLoad = loadedId.current !== id;
    (async () => {
      try {
        const data = await apiFetch<PresetDetail>(base, `/v1/presets/${encodeURIComponent(id)}`);
        const [info, imageRatio] = firstLoad
          ? await Promise.all([loadPresetInfo(data.presetUrl), loadRatio(data.previewUrl)])
          : [null, 0];
        if (cancelled) return;
        if (info) {
          setPalette(info.palette);
          setCanvas(info.canvas);
        }
        if (imageRatio) setRatio(imageRatio);
        loadedId.current = id;
        setPreset(data);
        setError('');
      } catch (err) {
        if (cancelled) return;
        setError(errorText(err));
      }
      setLoading(false);
    })();
    return () => {
      cancelled = true;
    };
  }, [base, id, session.ready, session.signedIn]);

  useEffect(
    () => () => {
      if (hintTimer.current) clearTimeout(hintTimer.current);
    },
    [],
  );

  useLayoutEffect(() => {
    const forget = () => sessionStorage.removeItem('presets:browse');
    window.addEventListener('pagehide', forget);
    return () => {
      window.removeEventListener('pagehide', forget);
      if (!/\/presets(\/view)?\/?$/.test(window.location.pathname)) forget();
    };
  }, []);

  const install = () => {
    if (!preset) return;
    setHint(false);
    if (hintTimer.current) clearTimeout(hintTimer.current);
    window.location.href = `serpantinum://preset/${preset.id}`;
    hintTimer.current = setTimeout(() => setHint(true), 1500);
  };

  const toggleLike = async () => {
    if (!preset) return;
    if (!session.signedIn) {
      session.signIn();
      return;
    }
    const previous = preset;
    const liking = !previous.likedByMe;
    setBusy(true);
    setPreset({...previous, likedByMe: liking, likes: Math.max(0, previous.likes + (liking ? 1 : -1))});
    if (liking) setBurst((value) => value + 1);
    try {
      const result = await apiFetch<{likes: number}>(base, `/v1/presets/${previous.id}/like`, {
        method: liking ? 'PUT' : 'DELETE',
      });
      setPreset((current) => (current ? {...current, likes: result.likes} : current));
    } catch (err) {
      setPreset(previous);
      setMessage(errorText(err));
    }
    setBusy(false);
  };

  const submitReport = async () => {
    if (!preset) return;
    setBusy(true);
    try {
      await apiFetch<void>(base, `/v1/presets/${preset.id}/report`, {
        method: 'POST',
        headers: {'Content-Type': 'application/json'},
        body: JSON.stringify({reason: reason.trim()}),
      });
      setMessage('Thanks, your report was sent.');
      setDialog(null);
      setReason('');
    } catch (err) {
      setMessage(errorText(err));
      setDialog(null);
    }
    setBusy(false);
  };

  const submitDelete = async () => {
    if (!preset) return;
    setBusy(true);
    try {
      await apiFetch<void>(base, `/v1/presets/${preset.id}`, {method: 'DELETE'});
      setPreset(null);
      setError('This preset was deleted.');
    } catch (err) {
      setMessage(errorText(err));
    }
    setDialog(null);
    setBusy(false);
  };

  const canDelete = !!preset && (preset.mine || !!session.me?.isAdmin);

  const sideRef = useRef<HTMLDivElement>(null);
  const [sideHeight, setSideHeight] = useState(0);

  useLayoutEffect(() => {
    const el = sideRef.current;
    if (!el) return undefined;
    setSideHeight(el.getBoundingClientRect().height);
    const observer = new ResizeObserver(([entry]) => setSideHeight(entry.contentRect.height));
    observer.observe(el);
    return () => observer.disconnect();
  }, [preset?.id]);

  return (
    <div className={`${styles.page} ${styles.pageWide}`}>
      <div className={preset ? styles.viewColumn : undefined}>
        <div className={styles.header}>
          <Link to={`/presets${sessionStorage.getItem('presets:search') ?? ''}`} className={styles.button}>
            <svg viewBox="0 0 24 24" className={styles.backIcon} aria-hidden="true">
              <path d="M19 12H5m0 0l6-6m-6 6l6 6" />
            </svg>
            All presets
          </Link>
          <AuthBar session={session} />
        </div>

        {message && <div className={`${styles.notice} ${styles.noticeOk}`}>{message}</div>}

        {loading && (
          <div className={styles.viewLayout}>
            <div className={`${styles.skeleton} ${styles.previewSkeleton}`} />
            <div className={styles.side}>
              <div className={`${styles.skeleton} ${styles.lineSkeleton}`} />
              <div className={`${styles.skeleton} ${styles.blockSkeleton}`} />
            </div>
          </div>
        )}

        {!loading && !preset && (
          <div className={styles.state}>
            <p className={styles.stateTitle}>Preset unavailable</p>
            <p>{error}</p>
          </div>
        )}

        {preset && (
          <div className={`${styles.viewLayout} ${sideHeight ? styles.viewReady : ''}`}>
            <div className={styles.viewMain} style={{width: sideHeight ? sideHeight * ratio : undefined}}>
              <PreviewCarousel
                alt={preset.name}
                ratio={ratio}
                slides={[
                  {src: preset.previewUrl, label: 'Desktop'},
                  ...(preset.lockPreviewUrls ?? []).map((src, i) => ({src, label: i === 0 ? 'Lockscreen' : 'Unlock'})),
                ]}>
                {preset.videoUrl && (
                  <span className={styles.liveBadge}>
                    <svg viewBox="0 0 24 24" aria-hidden="true">
                      <path d="M8 5.5v13l10.5-6.5z" />
                    </svg>
                    Live
                  </span>
                )}
              </PreviewCarousel>
              <Comments
                base={base}
                presetId={preset.id}
                presetMine={preset.mine}
                total={preset.comments ?? 0}
                session={session}
              />
            </div>

            <div className={styles.sideColumn}>
              <div ref={sideRef} className={styles.side}>
                <div>
                  <h1 className={styles.sideTitle}>{preset.name}</h1>
                  {preset.description && <p className={styles.description}>{preset.description}</p>}
                </div>

                <Link to={`/presets?author=${encodeURIComponent(preset.author.login)}`} className={styles.authorLink}>
                  <img src={preset.author.avatar} alt="" className={styles.avatar} />
                  {preset.author.login}
                </Link>

                <div className={styles.statRow}>
                  <span>{formatCount(preset.downloads)} {preset.downloads === 1 ? 'install' : 'installs'}</span>
                  <span>{new Date(preset.created).toLocaleDateString()}</span>
                </div>

                {preset.tags.length > 0 && (
                  <div className={styles.tagRow}>
                    {preset.tags.map((tag) => (
                      <Link key={tag} to={`/presets?tag=${encodeURIComponent(tag)}`} className={`${styles.tag} ${styles.tagLink}`}>
                        {tag}
                      </Link>
                    ))}
                  </div>
                )}

                <div className={styles.actions}>
                  <button type="button" className={styles.buttonPrimary} onClick={install}>
                    Install
                  </button>
                  <button
                    type="button"
                    className={`${styles.button} ${styles.likeButton} ${preset.likedByMe ? styles.likeActive : ''}`}
                    aria-pressed={preset.likedByMe}
                    aria-label={preset.likedByMe ? 'Unlike' : 'Like'}
                    disabled={busy}
                    onClick={toggleLike}>
                    <span className={styles.heartWrap}>
                      <svg
                        key={preset.likedByMe ? `on-${burst}` : 'off'}
                        className={`${styles.heart} ${preset.likedByMe ? styles.heartOn : ''}`}
                        viewBox="0 0 24 24"
                        aria-hidden="true">
                        <path d="M12 20.5s-7.5-4.6-9.3-9.3C1.5 8 3.3 4.8 6.6 4.8c1.9 0 3.7 1 5.4 3 1.7-2 3.5-3 5.4-3 3.3 0 5.1 3.2 3.9 6.4-1.8 4.7-9.3 9.3-9.3 9.3z" />
                      </svg>
                      {preset.likedByMe && burst > 0 && (
                        <span key={burst} className={styles.burst} aria-hidden="true">
                          {Array.from({length: 8}, (_, i) => (
                            <i key={i} style={{'--angle': `${i * 45}deg`} as CSSProperties} />
                          ))}
                        </span>
                      )}
                    </span>
                    <span key={preset.likes} className={styles.likeCount}>
                      {formatCount(preset.likes)}
                    </span>
                  </button>
                  <a
                    className={styles.button}
                    href={preset.videoUrl ?? preset.wallpaperUrl}
                    download
                    target="_blank"
                    rel="noopener noreferrer">
                    {preset.videoUrl ? 'Download video wallpaper' : 'Download wallpaper'}
                  </a>
                </div>

                {hint && (
                  <div className={styles.hint}>
                    Nothing happened, or your system said no app can open this link? Make sure Serpantinum is running and
                    up to date, restart it, then try again.
                  </div>
                )}

                {palette.length > 0 && (
                  <div className={styles.panel}>
                    <h2 className={styles.panelTitle}>Palette</h2>
                    <div className={styles.swatches}>
                      {palette.map(([key, color]) => (
                        <div key={key} className={styles.swatch} style={{background: color}} title={`${key} ${color}`} />
                      ))}
                    </div>
                  </div>
                )}

                {canvas && (
                  <div className={styles.meta}>
                    Made for a {canvas.width} x {canvas.height} display
                  </div>
                )}

                <div className={styles.meta}>
                  {preset.wallpaperWidth} x {preset.wallpaperHeight} {preset.videoUrl ? 'video wallpaper' : 'wallpaper'}
                  {preset.shellVersion ? ` · Serpantinum ${preset.shellVersion}` : ''}
                </div>
              </div>

              <MoreFromAuthor base={base} login={preset.author.login} excludeId={preset.id} />

              <div className={`${styles.actions} ${styles.sideFooter}`}>
                {!preset.mine && (
                  <button
                    type="button"
                    className={styles.button}
                    onClick={() => (session.signedIn ? setDialog('report') : session.signIn())}>
                    Report
                  </button>
                )}
                {canDelete && (
                  <button type="button" className={styles.buttonDanger} onClick={() => setDialog('delete')}>
                    Delete
                  </button>
                )}
              </div>
            </div>
          </div>
        )}
      </div>

      {dialog === 'report' && (
        <Modal title="Report this preset" onClose={() => setDialog(null)}>
          <div className={styles.field}>
            <label className={styles.label} htmlFor="report-reason">
              Reason
            </label>
            <textarea
              id="report-reason"
              className={styles.textarea}
              maxLength={300}
              value={reason}
              onChange={(event) => setReason(event.target.value)}
              placeholder="What is wrong with this preset?"
            />
          </div>
          <div className={styles.modalActions}>
            <button type="button" className={styles.button} onClick={() => setDialog(null)}>
              Cancel
            </button>
            <button
              type="button"
              className={styles.buttonPrimary}
              disabled={busy || reason.trim().length < 3}
              onClick={submitReport}>
              Send report
            </button>
          </div>
        </Modal>
      )}

      {dialog === 'delete' && (
        <Modal title="Delete this preset?" onClose={() => setDialog(null)}>
          <p className={styles.meta}>The preset, its preview and its wallpaper will be removed permanently.</p>
          <div className={styles.modalActions}>
            <button type="button" className={styles.button} onClick={() => setDialog(null)}>
              Cancel
            </button>
            <button type="button" className={styles.buttonDanger} disabled={busy} onClick={submitDelete}>
              Delete
            </button>
          </div>
        </Modal>
      )}
    </div>
  );
}

export default function PresetViewPage(): ReactNode {
  return (
    <Layout title="Preset" description="Install a Serpantinum community preset">
      <BrowserOnly>{() => <View />}</BrowserOnly>
    </Layout>
  );
}
