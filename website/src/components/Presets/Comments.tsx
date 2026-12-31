import {useCallback, useEffect, useState, type FormEvent, type ReactNode} from 'react';
import Link from '@docusaurus/Link';
import {ApiError, apiFetch, errorText, type SessionState} from './api';
import {
  commentsPath,
  fetchCommentsPage,
  getCachedComments,
  invalidateComments,
  invalidatePresetDetail,
  type CommentItem,
} from './cache';
import {avatarUrl} from './media';
import styles from './styles.module.css';

const MAX_LENGTH = 200;
const COOLDOWN_SECONDS = {comment: 60, reply: 10};

interface Props {
  base: string;
  id: string;
  mine: boolean;
  hidden?: boolean;
  total?: number;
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

interface CommentFormProps {
  avatar: string;
  label: string;
  action: string;
  initial?: string;
  autoFocus?: boolean;
  cooldown: number;
  onSubmit: (body: string) => Promise<void>;
  onCancel?: () => void;
}

function CommentForm({
  avatar,
  label,
  action,
  initial = '',
  autoFocus = false,
  cooldown,
  onSubmit,
  onCancel,
}: CommentFormProps): ReactNode {
  const [text, setText] = useState(initial);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const body = text.replace(/\s+/g, ' ').trim();
  const length = [...body].length;

  const submit = async (event: FormEvent) => {
    event.preventDefault();
    if (busy || !body || length > MAX_LENGTH || cooldown > 0) return;
    setBusy(true);
    setError('');
    try {
      await onSubmit(body);
      setText('');
    } catch (err) {
      setError(commentError(err));
    }
    setBusy(false);
  };

  return (
    <>
      <form className={styles.commentForm} onSubmit={submit}>
        <img
          src={avatarUrl(avatar, 64)}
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
          placeholder={label}
          aria-label={label}
          autoFocus={autoFocus}
          onChange={(event) => setText(event.target.value)}
          onKeyDown={(event) => {
            if (event.key === 'Escape') onCancel?.();
          }}
        />
        <button
          type="submit"
          className={styles.buttonPrimary}
          disabled={busy || !body || length > MAX_LENGTH || cooldown > 0}>
          {cooldown > 0 ? `Wait ${cooldown} s` : action}
        </button>
      </form>
      {length > MAX_LENGTH - 40 && (
        <div className={`${styles.meta} ${length > MAX_LENGTH ? styles.commentOver : ''}`}>
          {length} / {MAX_LENGTH}
        </div>
      )}
      {error && <div className={styles.notice}>{error}</div>}
    </>
  );
}

export default function Comments({
  base,
  id,
  mine,
  hidden = false,
  total = 0,
  session,
}: Props): ReactNode {
  const initialCached = getCachedComments(id);
  const [comments, setComments] = useState<CommentItem[]>(() => initialCached?.comments ?? []);
  const [next, setNext] = useState<number | null>(() => initialCached?.next ?? null);
  const [loading, setLoading] = useState(!initialCached);
  const [error, setError] = useState('');
  const [cooldown, setCooldown] = useState({comment: 0, reply: 0});
  const [replyTo, setReplyTo] = useState<{thread: number; comment: CommentItem} | null>(null);
  const [count, setCount] = useState(total);

  useEffect(() => {
    setCount(total);
  }, [id, total]);

  const load = useCallback(
    async (before: number | null) => {
      const page = await fetchCommentsPage(base, id, before, hidden);
      setComments((current) => (before ? [...current, ...page.comments] : page.comments));
      setNext(page.next);
    },
    [base, id, hidden],
  );

  useEffect(() => {
    const cached = getCachedComments(id);
    if (cached) {
      setComments(cached.comments);
      setNext(cached.next);
      if (cached.total !== undefined) setCount(cached.total);
      setLoading(false);
      return;
    }
    let cancelled = false;
    setLoading(true);
    fetchCommentsPage(base, id, null, hidden)
      .then((page) => {
        if (cancelled) return;
        setComments(page.comments);
        setNext(page.next);
        if (page.total !== undefined) setCount(page.total);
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
  }, [base, id, hidden]);

  useEffect(() => {
    if (cooldown.comment <= 0 && cooldown.reply <= 0) return undefined;
    const timer = setTimeout(
      () =>
        setCooldown((value) => ({comment: Math.max(0, value.comment - 1), reply: Math.max(0, value.reply - 1)})),
      1000,
    );
    return () => clearTimeout(timer);
  }, [cooldown]);

  const post = async (body: string, thread?: number, parent?: number) => {
    const kind = parent ? 'reply' : 'comment';
    try {
      const comment = await apiFetch<CommentItem>(base, commentsPath(id), {
        method: 'POST',
        headers: {'Content-Type': 'application/json'},
        body: JSON.stringify({body, parent}),
      });
      invalidateComments(id);
      invalidatePresetDetail(id);
      setComments((current) =>
        thread
          ? current.map((item) => (item.id === thread ? {...item, replies: [...(item.replies ?? []), comment]} : item))
          : [comment, ...current],
      );
      setCount((value) => value + 1);
      setCooldown((value) => ({...value, [kind]: COOLDOWN_SECONDS[kind]}));
      if (thread) setReplyTo(null);
    } catch (err) {
      if (err instanceof ApiError && err.code === 'comment_cooldown') {
        setCooldown((value) => ({...value, [kind]: COOLDOWN_SECONDS[kind]}));
      }
      throw err;
    }
  };

  const remove = async (comment: CommentItem) => {
    setError('');
    try {
      await apiFetch<void>(base, `${commentsPath(id)}/${comment.id}`, {method: 'DELETE'});
      invalidateComments(id);
      invalidatePresetDetail(id);
      setComments((current) =>
        current
          .filter((item) => item.id !== comment.id)
          .map((item) => ({...item, replies: item.replies?.filter((reply) => reply.id !== comment.id)})),
      );
      setCount((value) => Math.max(0, value - 1 - (comment.replies?.length ?? 0)));
    } catch (err) {
      setError(errorText(err));
    }
  };

  const me = session.me;
  const canDelete = (comment: CommentItem) =>
    !!me && (mine || me.isAdmin || me.login.toLowerCase() === comment.author.login.toLowerCase());

  const renderComment = (comment: CommentItem, thread: number): ReactNode => (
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
        <div className={styles.commentMain}>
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
                onClick={() => void remove(comment)}>
                <svg viewBox="0 0 24 24" aria-hidden="true">
                  <path d="M6 6l12 12M18 6L6 18" />
                </svg>
              </button>
            )}
          </div>
          <p className={styles.commentBody}>{comment.body}</p>
          {session.ready && (
            <button
              type="button"
              className={styles.commentReply}
              title={me ? undefined : 'Sign in to reply'}
              onClick={() => (me ? setReplyTo({thread, comment}) : session.signIn())}>
              Reply
            </button>
          )}
        </div>
        {!!comment.replies?.length && (
          <ul className={`${styles.commentList} ${styles.commentReplies}`}>
            {comment.replies.map((reply) => renderComment(reply, thread))}
          </ul>
        )}
        {me && comment.id === thread && replyTo?.thread === thread && (
          <div className={styles.commentReplyForm}>
            <CommentForm
              key={replyTo.comment.id}
              avatar={me.avatar}
              label={`Reply to ${replyTo.comment.author.login}`}
              action="Reply"
              initial={replyTo.comment.id === thread ? '' : `@${replyTo.comment.author.login} `}
              autoFocus
              cooldown={cooldown.reply}
              onSubmit={(body) => post(body, thread, replyTo.comment.id)}
              onCancel={() => setReplyTo(null)}
            />
          </div>
        )}
      </div>
    </li>
  );

  return (
    <section className={`${styles.panel} ${styles.comments}`}>
      <h2 className={styles.panelTitle}>
        Comments
        {count > 0 && <span className={styles.commentCount}>{count}</span>}
      </h2>

      {session.signedIn && me ? (
        <CommentForm
          avatar={me.avatar}
          label="Leave a comment"
          action="Post"
          cooldown={cooldown.comment}
          onSubmit={(body) => post(body)}
        />
      ) : (
        session.ready && (
          <button type="button" className={`${styles.button} ${styles.commentSignIn}`} onClick={session.signIn}>
            Sign in to comment
          </button>
        )
      )}

      {error && <div className={styles.notice}>{error}</div>}

      {!loading && comments.length === 0 && (
        <p className={styles.commentEmpty}>No comments yet. Be the first to share what you think.</p>
      )}

      <ul className={styles.commentList}>{comments.map((comment) => renderComment(comment, comment.id))}</ul>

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
