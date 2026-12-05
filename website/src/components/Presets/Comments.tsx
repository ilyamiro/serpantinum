import {useCallback, useEffect, useState, type FormEvent, type ReactNode} from 'react';
import Link from '@docusaurus/Link';
import {ApiError, apiFetch, errorText, type SessionState} from './api';
import {
  fetchCommentsPage,
  getCachedComments,
  invalidateComments,
  invalidatePresetDetail,
  type CommentItem,
} from './cache';
import {avatarUrl} from './media';
import styles from './styles.module.css';

const MAX_LENGTH = 200;
const COOLDOWN_SECONDS = 60;

interface Props {
  base: string;
  presetId: string;
  presetMine: boolean;
  presetHidden?: boolean;
  total: number;
  session: SessionState;
}

const relative = new Intl.RelativeTimeFormat('en', {numeric: 'auto'});

function timeAgo(ms: number): string {
  const seconds = Math.round((ms - Date.now()) / 1000);
  const steps: [Intl.RelativeTimeFormatUnit, number][] = [
    ['year', 31_536_000],
    ['month', 2_592_000],
    ['week', 604_800],
    ['day', 86_400],
    ['hour', 3600],
    ['minute', 60],
  ];
  for (const [unit, size] of steps) {
    if (Math.abs(seconds) >= size) return relative.format(Math.round(seconds / size), unit);
  }
  return 'just now';
}

function commentError(error: unknown): string {
  if (error instanceof ApiError && error.code === 'account_too_new') {
    return 'Your GitHub account must be at least 30 days old to comment.';
  }
  return errorText(error);
}

export default function Comments({
  base,
  presetId,
  presetMine,
  presetHidden = false,
  total,
  session,
}: Props): ReactNode {
  const initialCached = getCachedComments(presetId);
  const [comments, setComments] = useState<CommentItem[]>(() => initialCached?.comments ?? []);
  const [next, setNext] = useState<number | null>(() => initialCached?.next ?? null);
  const [loading, setLoading] = useState(!initialCached);
  const [text, setText] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [cooldown, setCooldown] = useState(0);
  const [count, setCount] = useState(total);

  useEffect(() => {
    setCount(total);
  }, [presetId, total]);

  const load = useCallback(
    async (before: number | null) => {
      const page = await fetchCommentsPage(base, presetId, before, presetHidden);
      setComments((current) => (before ? [...current, ...page.comments] : page.comments));
      setNext(page.next);
    },
    [base, presetId, presetHidden],
  );

  useEffect(() => {
    const cached = getCachedComments(presetId);
    if (cached) {
      setComments(cached.comments);
      setNext(cached.next);
      setLoading(false);
      return;
    }
    let cancelled = false;
    setLoading(true);
    fetchCommentsPage(base, presetId, null, presetHidden)
      .then((page) => {
        if (cancelled) return;
        setComments(page.comments);
        setNext(page.next);
      })
      .catch(() => {
        if (!cancelled) setComments([]);
      })
      .finally(() => {
        if (!cancelled) setLoading(false);
      });
    return () => {
      cancelled = true;
    };
  }, [base, presetId, presetHidden]);

  useEffect(() => {
    if (cooldown <= 0) return undefined;
    const timer = setTimeout(() => setCooldown((value) => value - 1), 1000);
    return () => clearTimeout(timer);
  }, [cooldown]);

  const body = text.replace(/\s+/g, ' ').trim();
  const length = [...body].length;

  const submit = async (event: FormEvent) => {
    event.preventDefault();
    if (!body || length > MAX_LENGTH || cooldown > 0) return;
    setBusy(true);
    setError('');
    try {
      const comment = await apiFetch<CommentItem>(base, `/v1/presets/${presetId}/comments`, {
        method: 'POST',
        headers: {'Content-Type': 'application/json'},
        body: JSON.stringify({body}),
      });
      invalidateComments(presetId);
      invalidatePresetDetail(presetId);
      setComments((current) => [comment, ...current]);
      setCount((value) => value + 1);
      setText('');
      setCooldown(COOLDOWN_SECONDS);
    } catch (err) {
      if (err instanceof ApiError && err.code === 'comment_cooldown') setCooldown(COOLDOWN_SECONDS);
      setError(commentError(err));
    }
    setBusy(false);
  };

  const remove = async (id: number) => {
    setError('');
    try {
      await apiFetch<void>(base, `/v1/presets/${presetId}/comments/${id}`, {method: 'DELETE'});
      invalidateComments(presetId);
      invalidatePresetDetail(presetId);
      setComments((current) => current.filter((comment) => comment.id !== id));
      setCount((value) => Math.max(0, value - 1));
    } catch (err) {
      setError(errorText(err));
    }
  };

  const me = session.me;
  const canDelete = (comment: CommentItem) =>
    !!me && (presetMine || me.isAdmin || me.login.toLowerCase() === comment.author.login.toLowerCase());

  return (
    <section className={`${styles.panel} ${styles.comments}`}>
      <h2 className={styles.panelTitle}>
        Comments
        {count > 0 && <span className={styles.commentCount}>{count}</span>}
      </h2>

      {session.signedIn && me ? (
        <form className={styles.commentForm} onSubmit={submit}>
          <img
            src={avatarUrl(me.avatar, 64)}
            alt=""
            width={32}
            height={32}
            decoding="async"
            className={styles.commentAvatar}
          />
          <input
            className={styles.input}
            value={text}
            maxLength={MAX_LENGTH + 20}
            placeholder="Leave a comment"
            aria-label="Comment"
            onChange={(event) => setText(event.target.value)}
          />
          <button
            type="submit"
            className={styles.buttonPrimary}
            disabled={busy || !body || length > MAX_LENGTH || cooldown > 0}>
            {cooldown > 0 ? `Wait ${cooldown} s` : 'Post'}
          </button>
        </form>
      ) : (
        session.ready && (
          <button type="button" className={`${styles.button} ${styles.commentSignIn}`} onClick={session.signIn}>
            Sign in to comment
          </button>
        )
      )}

      {length > MAX_LENGTH - 40 && (
        <div className={`${styles.meta} ${length > MAX_LENGTH ? styles.commentOver : ''}`}>
          {length} / {MAX_LENGTH}
        </div>
      )}
      {error && <div className={styles.notice}>{error}</div>}

      {!loading && comments.length === 0 && (
        <p className={styles.commentEmpty}>No comments yet. Be the first to share what you think.</p>
      )}

      <ul className={styles.commentList}>
        {comments.map((comment) => (
          <li key={comment.id} className={styles.comment}>
            <img
              src={avatarUrl(comment.author.avatar, 64)}
              alt=""
              width={32}
              height={32}
              loading="lazy"
              decoding="async"
              className={styles.commentAvatar}
            />
            <div className={styles.commentContent}>
              <div className={styles.commentHead}>
                <Link to={`/presets?author=${encodeURIComponent(comment.author.login)}`} className={styles.authorLink}>
                  {comment.author.login}
                </Link>
                <span className={styles.meta} title={new Date(comment.created).toLocaleString()}>
                  {timeAgo(comment.created)}
                </span>
                {canDelete(comment) && (
                  <button
                    type="button"
                    className={styles.commentDelete}
                    aria-label="Delete comment"
                    title="Delete comment"
                    onClick={() => void remove(comment.id)}>
                    <svg viewBox="0 0 24 24" aria-hidden="true">
                      <path d="M6 6l12 12M18 6L6 18" />
                    </svg>
                  </button>
                )}
              </div>
              <p className={styles.commentBody}>{comment.body}</p>
            </div>
          </li>
        ))}
      </ul>

      {next && (
        <div className={styles.loadMore}>
          <button type="button" className={styles.button} onClick={() => void load(next).catch(() => {})}>
            Show more
          </button>
        </div>
      )}
    </section>
  );
}
