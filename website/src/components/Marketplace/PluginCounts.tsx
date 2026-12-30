import type {ReactNode} from 'react';
import {formatCount} from '@site/src/components/Presets/api';
import styles from '@site/src/components/Presets/styles.module.css';
import BookmarkIcon from './BookmarkIcon';
import type {PluginStats} from './registry';

export default function PluginCounts({id, stats}: {id: string; stats: PluginStats}): ReactNode {
  const downloads = stats.downloads && (stats.downloads[id] ?? 0);
  const bookmarks = stats.bookmarks && (stats.bookmarks[id] ?? 0);
  const comments = stats.comments && (stats.comments[id] ?? 0);
  return (
    <>
      {downloads !== undefined && (
        <span title="Installs">
          <svg viewBox="0 0 24 24" className={styles.statIcon} aria-hidden="true">
            <path d="M12 3v12m0 0l-4.5-4.5M12 15l4.5-4.5M5 19h14" />
          </svg>
          {formatCount(downloads)}
        </span>
      )}
      {bookmarks !== undefined && (
        <span title="Bookmarks">
          <BookmarkIcon className={styles.statIcon} />
          {formatCount(bookmarks)}
        </span>
      )}
      {comments !== undefined && (
        <span title="Comments">
          <svg viewBox="0 0 24 24" className={styles.statIcon} aria-hidden="true">
            <path d="M5 5h14a1 1 0 011 1v9a1 1 0 01-1 1h-8l-4 3.5V16H5a1 1 0 01-1-1V6a1 1 0 011-1z" />
          </svg>
          {formatCount(comments)}
        </span>
      )}
    </>
  );
}
