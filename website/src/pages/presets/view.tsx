import {useEffect, useLayoutEffect, useRef, useState, type CSSProperties, type ReactNode} from 'react';
import Head from '@docusaurus/Head';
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
  banUser,
  errorText,
  formatCount,
  personalizeDetail,
  rememberLike,
  usePresetsApi,
  useSession,
  type PresetDetail,
  type PresetSummary,
} from '@site/src/components/Presets/api';
import {
  fetchPresetCanvas,
  fetchPresetDetail,
  getCachedCanvas,
  getCachedDetail,
  getCachedSummary,
  invalidateBrowseCaches,
  invalidatePresetDetail,
  setCachedDetail,
  type CanvasSize,
} from '@site/src/components/Presets/cache';
import {avatarUrl, getCachedRatio, getLoadedThumb} from '@site/src/components/Presets/media';
import styles from '@site/src/components/Presets/styles.module.css';

const PALETTE_SLOTS = 22;

function paletteEntries(detail: PresetDetail | null): [string, string][] {
  return detail?.palette ? Object.entries(detail.palette) : [];
}

function View(): ReactNode {
  const base = usePresetsApi();
  const session = useSession();
  const {search} = useLocation();
  const id = new URLSearchParams(search).get('id') ?? '';

  const cachedInitialDetail = id ? getCachedDetail(id) : null;
  const initialDetail = cachedInitialDetail && personalizeDetail(cachedInitialDetail, session.me);
  const initialSummary = initialDetail ?? (id ? getCachedSummary(id) : null);

  const [detail, setDetail] = useState<PresetDetail | null>(initialDetail);
  const [summary, setSummary] = useState<PresetSummary | null>(initialSummary);
  const [canvas, setCanvas] = useState<CanvasSize | null>(() =>
    initialDetail?.presetUrl ? (getCachedCanvas(initialDetail.presetUrl) ?? null) : null,
  );
  const [ratio, setRatio] = useState<number>(() =>
    initialSummary?.previewUrl ? (getCachedRatio(initialSummary.previewUrl) ?? 16 / 9) : 16 / 9,
  );
  const [loading, setLoading] = useState(!initialSummary);
  const [error, setError] = useState('');
  const [message, setMessage] = useState('');
  const [hint, setHint] = useState(false);
  const [dialog, setDialog] = useState<'plugins' | 'report' | 'delete' | 'ban' | null>(null);
  const [reason, setReason] = useState('');
  const [busy, setBusy] = useState(false);
  const [burst, setBurst] = useState(0);
  const hintTimer = useRef<ReturnType<typeof setTimeout> | null>(null);
  const prevSignedIn = useRef<boolean | null>(null);
  const meRef = useRef(session.me);
  meRef.current = session.me;

  useEffect(() => {
    if (!id) {
      setDetail(null);
      setSummary(null);
      setCanvas(null);
      setError('This preset was not found. It may have been removed.');
      setLoading(false);
      return undefined;
    }

    const authChanged = prevSignedIn.current !== null && prevSignedIn.current !== session.signedIn;
    if (session.ready) prevSignedIn.current = session.signedIn;

    const storedDetail = authChanged ? null : getCachedDetail(id);
    const cachedDetail = storedDetail && personalizeDetail(storedDetail, session.me);
    const cachedSummary = cachedDetail ?? getCachedSummary(id);

    setDetail(cachedDetail);
    setSummary(cachedSummary);
    setError('');
    setHint(false);
    setMessage('');

    if (cachedSummary?.previewUrl) {
      const knownRatio = getCachedRatio(cachedSummary.previewUrl);
      setRatio(knownRatio ?? 16 / 9);
    } else {
      setRatio(16 / 9);
    }

    if (cachedDetail?.presetUrl) {
      const knownCanvas = getCachedCanvas(cachedDetail.presetUrl);
      setCanvas(knownCanvas ?? null);
    } else {
      setCanvas(null);
    }

    setLoading(!cachedSummary);

    let cancelled = false;
    fetchPresetDetail(base, id, authChanged)
      .then((loaded) => {
        if (cancelled) return;
        const data = personalizeDetail(loaded, meRef.current);
        setDetail(data);
        setSummary(data);
        setError('');
        setLoading(false);
        const knownRatio = getCachedRatio(data.previewUrl);
        if (knownRatio) setRatio(knownRatio);
        if (data.presetUrl) {
          const knownCanvas = getCachedCanvas(data.presetUrl);
          if (knownCanvas !== undefined) {
            setCanvas(knownCanvas);
          } else {
            fetchPresetCanvas(data.presetUrl).then((loadedCanvas) => {
              if (!cancelled && loadedCanvas) setCanvas(loadedCanvas);
            });
          }
        }
      })
      .catch((err) => {
        if (cancelled) return;
        setDetail(null);
        setSummary(null);
        setError(errorText(err));
        setLoading(false);
      });

    return () => {
      cancelled = true;
    };
  }, [base, id, session.signedIn]);

  useEffect(() => {
    setDetail((current) => current && personalizeDetail(current, session.me));
  }, [session.me]);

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

  const display = detail ?? summary;
  const palette = paletteEntries(detail);
  const [accentA, accentB] = display?.accent ?? [];
  const placeholderGradient = accentA && accentB ? `linear-gradient(135deg, ${accentA}, ${accentB})` : undefined;
  const placeholderSrc = display?.previewUrl ? getLoadedThumb(display.previewUrl) : null;

  const install = () => {
    if (!display) return;
    setDialog(null);
    setHint(false);
    if (hintTimer.current) clearTimeout(hintTimer.current);
    window.location.href = `serpantinum://preset/${display.id}`;
    hintTimer.current = setTimeout(() => setHint(true), 1500);
  };

  const toggleLike = async () => {
    if (!detail) return;
    if (!session.signedIn) {
      session.signIn();
      return;
    }
    const previous = detail;
    const liking = !previous.likedByMe;
    const optimistic: PresetDetail = {
      ...previous,
      likedByMe: liking,
      likes: Math.max(0, previous.likes + (liking ? 1 : -1)),
    };
    setBusy(true);
    rememberLike(previous.id, liking);
    setDetail(optimistic);
    setSummary(optimistic);
    setCachedDetail(optimistic);
    if (liking) setBurst((value) => value + 1);
    try {
      const result = await apiFetch<{likes: number}>(base, `/v1/presets/${previous.id}/like`, {
        method: liking ? 'PUT' : 'DELETE',
      });
      setDetail((current) => {
        if (!current) return current;
        const nextDetail = {...current, likes: result.likes};
        setCachedDetail(nextDetail);
        return nextDetail;
      });
      invalidateBrowseCaches();
    } catch (err) {
      rememberLike(previous.id, previous.likedByMe);
      setDetail(previous);
      setSummary(previous);
      setCachedDetail(previous);
      setMessage(errorText(err));
    }
    setBusy(false);
  };

  const submitReport = async () => {
    if (!detail) return;
    setBusy(true);
    try {
      await apiFetch<void>(base, `/v1/presets/${detail.id}/report`, {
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
    if (!detail) return;
    setBusy(true);
    try {
      await apiFetch<void>(base, `/v1/presets/${detail.id}`, {method: 'DELETE'});
      invalidatePresetDetail(detail.id);
      invalidateBrowseCaches();
      setDetail(null);
      setSummary(null);
      setError('This preset was deleted.');
    } catch (err) {
      setMessage(errorText(err));
    }
    setDialog(null);
    setBusy(false);
  };

  const submitBan = async () => {
    if (!detail) return;
    const login = detail.author.login;
    setBusy(true);
    try {
      const result = await banUser(base, login);
      invalidatePresetDetail(detail.id);
      invalidateBrowseCaches();
      setDetail(null);
      setSummary(null);
      setMessage(
        result.deleted > 0
          ? `Banned ${login} and deleted ${result.deleted} ${result.deleted === 1 ? 'preset' : 'presets'}.`
          : `Banned ${login}.`,
      );
      setError(`This preset was removed because ${login} was banned.`);
    } catch (err) {
      setMessage(errorText(err));
    }
    setDialog(null);
    setBusy(false);
  };

  const pluginLinks = (
    <div className={styles.tagRow}>
      {(detail?.plugins ?? []).map((plugin) => (
        <Link
          key={plugin.id}
          to={`/marketplace/view?id=${encodeURIComponent(plugin.id)}`}
          className={`${styles.tag} ${styles.tagLink}`}>
          {plugin.name}
        </Link>
      ))}
    </div>
  );

  const canDelete = !!detail && (detail.mine || !!session.me?.isAdmin);
  const canBan = !!detail && !!session.me?.isAdmin && !detail.mine;
  const isVideo = Boolean(detail ? detail.videoUrl : display?.video);

  const sideRef = useRef<HTMLDivElement>(null);
  const [sideHeight, setSideHeight] = useState(0);

  useLayoutEffect(() => {
    const el = sideRef.current;
    if (!el) return undefined;
    setSideHeight(el.getBoundingClientRect().height);
    const observer = new ResizeObserver(([entry]) => setSideHeight(entry.contentRect.height));
    observer.observe(el);
    return () => observer.disconnect();
  }, [display?.id]);

  return (
    <div className={`${styles.page} ${styles.pageWide}`}>
      <div className={display ? styles.viewColumn : undefined}>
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

        {!loading && !display && (
          <div className={styles.state}>
            <p className={styles.stateTitle}>Preset unavailable</p>
            <p>{error}</p>
          </div>
        )}

        {display && (
          <div className={`${styles.viewLayout} ${sideHeight ? styles.viewReady : ''}`}>
            <div className={styles.viewMain} style={{width: sideHeight ? sideHeight * ratio : undefined}}>
              <PreviewCarousel
                alt={display.name}
                ratio={ratio}
                placeholderSrc={placeholderSrc}
                placeholderGradient={placeholderGradient}
                onRatio={setRatio}
                slides={[
                  {src: display.previewUrl, label: 'Desktop'},
                  ...(detail?.lockPreviewUrls ?? []).map((src, i) => ({
                    src,
                    label: i === 0 ? 'Lockscreen' : 'Unlock',
                  })),
                ]}>
                {isVideo && (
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
                presetId={display.id}
                presetMine={Boolean(detail?.mine)}
                presetHidden={Boolean(detail?.hidden)}
                total={display.comments ?? 0}
                session={session}
              />
            </div>

            <div className={styles.sideColumn}>
              <div ref={sideRef} className={styles.side}>
                <div>
                  <h1 className={styles.sideTitle}>{display.name}</h1>
                  {display.description && <p className={styles.description}>{display.description}</p>}
                </div>

                <Link to={`/presets?author=${encodeURIComponent(display.author.login)}`} className={styles.authorLink}>
                  <img
                    src={avatarUrl(display.author.avatar, 48)}
                    alt=""
                    width={20}
                    height={20}
                    decoding="async"
                    className={styles.avatar}
                  />
                  {display.author.login}
                </Link>

                <div className={styles.statRow}>
                  <span>
                    {formatCount(display.downloads)} {display.downloads === 1 ? 'install' : 'installs'}
                  </span>
                  <span>{new Date(display.created).toLocaleDateString()}</span>
                </div>

                {display.tags.length > 0 && (
                  <div className={styles.tagRow}>
                    {display.tags.map((tag) => (
                      <Link
                        key={tag}
                        to={`/presets?tag=${encodeURIComponent(tag)}`}
                        className={`${styles.tag} ${styles.tagLink}`}>
                        {tag}
                      </Link>
                    ))}
                  </div>
                )}

                {!!detail?.plugins?.length && (
                  <div className={styles.panel}>
                    <h2 className={styles.panelTitle}>Made with plugins</h2>
                    <p className={styles.description} style={{marginBottom: '0.7rem'}}>
                      Install these before you apply the preset. Without them, parts of it will be missing.
                    </p>
                    {pluginLinks}
                  </div>
                )}

                <div className={styles.actions}>
                  <button
                    type="button"
                    className={styles.buttonPrimary}
                    onClick={() => (detail?.plugins?.length ? setDialog('plugins') : install())}>
                    Install
                  </button>
                  <button
                    type="button"
                    className={`${styles.button} ${styles.likeButton} ${detail?.likedByMe ? styles.likeActive : ''}`}
                    aria-pressed={Boolean(detail?.likedByMe)}
                    aria-label={detail?.likedByMe ? 'Unlike' : 'Like'}
                    disabled={busy || !detail}
                    onClick={toggleLike}>
                    <span className={styles.heartWrap}>
                      <svg
                        key={detail?.likedByMe ? `on-${burst}` : 'off'}
                        className={`${styles.heart} ${detail?.likedByMe ? styles.heartOn : ''}`}
                        viewBox="0 0 24 24"
                        aria-hidden="true">
                        <path d="M12 20.5s-7.5-4.6-9.3-9.3C1.5 8 3.3 4.8 6.6 4.8c1.9 0 3.7 1 5.4 3 1.7-2 3.5-3 5.4-3 3.3 0 5.1 3.2 3.9 6.4-1.8 4.7-9.3 9.3-9.3 9.3z" />
                      </svg>
                      {detail?.likedByMe && burst > 0 && (
                        <span key={burst} className={styles.burst} aria-hidden="true">
                          {Array.from({length: 8}, (_, i) => (
                            <i key={i} style={{'--angle': `${i * 45}deg`} as CSSProperties} />
                          ))}
                        </span>
                      )}
                    </span>
                    <span key={display.likes} className={styles.likeCount}>
                      {formatCount(display.likes)}
                    </span>
                  </button>
                  {detail ? (
                    <a
                      className={styles.button}
                      href={detail.videoUrl ?? detail.wallpaperUrl}
                      download
                      target="_blank"
                      rel="noopener noreferrer">
                      {detail.videoUrl ? 'Download video wallpaper' : 'Download wallpaper'}
                    </a>
                  ) : (
                    <button type="button" className={styles.button} disabled>
                      {isVideo ? 'Download video wallpaper' : 'Download wallpaper'}
                    </button>
                  )}
                </div>

                {hint && (
                  <div className={styles.hint}>
                    Nothing happened, or your system said no app can open this link? Make sure Serpantinum is running and
                    up to date, restart it, then try again.
                  </div>
                )}

                {palette.length > 0 ? (
                  <div className={styles.panel}>
                    <h2 className={styles.panelTitle}>Palette</h2>
                    <div className={styles.swatches}>
                      {palette.map(([key, color]) => (
                        <div key={key} className={styles.swatch} style={{background: color}} title={`${key} ${color}`} />
                      ))}
                    </div>
                  </div>
                ) : (
                  !detail && (
                    <div className={styles.panel}>
                      <h2 className={styles.panelTitle}>Palette</h2>
                      <div className={styles.swatches}>
                        {Array.from({length: PALETTE_SLOTS}, (_, i) => (
                          <div key={i} className={`${styles.swatch} ${styles.swatchPlaceholder}`} />
                        ))}
                      </div>
                    </div>
                  )
                )}

                {canvas && (
                  <div className={styles.meta}>
                    Made for a {canvas.width} x {canvas.height} display
                  </div>
                )}

                {detail ? (
                  <div className={styles.meta}>
                    {detail.wallpaperWidth} x {detail.wallpaperHeight} {detail.videoUrl ? 'video wallpaper' : 'wallpaper'}
                    {detail.shellVersion ? ` · Serpantinum ${detail.shellVersion}` : ''}
                  </div>
                ) : (
                  <div className={styles.meta}>&nbsp;</div>
                )}
              </div>

              <MoreFromAuthor base={base} login={display.author.login} excludeId={display.id} />

              {detail && (
                <div className={`${styles.actions} ${styles.sideFooter}`}>
                  {!detail.mine && (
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
                  {canBan && (
                    <button type="button" className={styles.buttonDanger} onClick={() => setDialog('ban')}>
                      Ban user
                    </button>
                  )}
                </div>
              )}
            </div>
          </div>
        )}
      </div>

      {dialog === 'plugins' && (
        <Modal title="This preset needs plugins" onClose={() => setDialog(null)}>
          <p className={styles.meta} style={{margin: 0}}>
            It was made with the plugins below. If you do not have them yet, install them first, or parts of the preset
            will be missing.
          </p>
          {pluginLinks}
          <div className={styles.modalActions}>
            <button type="button" className={styles.button} onClick={() => setDialog(null)}>
              Cancel
            </button>
            <button type="button" className={styles.buttonPrimary} onClick={install}>
              Install preset
            </button>
          </div>
        </Modal>
      )}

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

      {dialog === 'ban' && display && (
        <Modal title={`Ban ${display.author.login}?`} onClose={() => setDialog(null)}>
          <p className={styles.meta}>
            {display.author.login} will be blocked from posting new presets, liking, and commenting, and all of their
            existing presets will be deleted permanently. They will still be able to browse and download presets.
          </p>
          <div className={styles.modalActions}>
            <button type="button" className={styles.button} onClick={() => setDialog(null)}>
              Cancel
            </button>
            <button type="button" className={styles.buttonDanger} disabled={busy} onClick={submitBan}>
              Ban user
            </button>
          </div>
        </Modal>
      )}
    </div>
  );
}

function viewBootScript(apiBase: string): string {
  return `(function(){try{if(document.readyState!=='loading'||window.__serpBooted)return;window.__serpBooted=1;var b=${JSON.stringify(apiBase)};if(!b)return;var id=new URLSearchParams(location.search).get('id');if(!id)return;var st=window.__serpPrefetch=window.__serpPrefetch||{};var enc=encodeURIComponent(id);var detailUrl=b+'/v1/presets/'+enc+'?comments=1';st[detailUrl]=st[detailUrl]||fetch(detailUrl).then(function(r){return r.ok?r.json():null}).catch(function(){return null});st[detailUrl].then(function(d){if(!d||!d.previewUrl)return;var img=new Image();img.decoding='async';if(/^https:\\/\\/(raw\\.githubusercontent\\.com|github\\.com)\\//i.test(d.previewUrl)){var raw=encodeURIComponent(d.previewUrl.replace(/^https?:\\/\\//i,''));img.sizes='(max-width: 960px) 100vw, 70vw';img.srcset='https://wsrv.nl/?url='+raw+'&w=960&output=webp&q=86&we 960w, https://wsrv.nl/?url='+raw+'&w=1280&output=webp&q=86&we 1280w, https://wsrv.nl/?url='+raw+'&w=1600&output=webp&q=86&we 1600w';img.src='https://wsrv.nl/?url='+raw+'&w=1600&output=webp&q=86&we'}else{img.src=d.previewUrl}});}catch(e){}})();`;
}

export default function PresetViewPage(): ReactNode {
  const apiBase = usePresetsApi();
  return (
    <Layout title="Preset" description="Install a Serpantinum community preset">
      <Head>
        {apiBase && <link rel="preconnect" href={apiBase} crossOrigin="anonymous" />}
        <link rel="preconnect" href="https://wsrv.nl" crossOrigin="anonymous" />
        <link rel="dns-prefetch" href="https://avatars.githubusercontent.com" />
        <link rel="dns-prefetch" href="https://raw.githubusercontent.com" />
        {apiBase && <script>{viewBootScript(apiBase)}</script>}
      </Head>
      <BrowserOnly>{() => <View />}</BrowserOnly>
    </Layout>
  );
}
