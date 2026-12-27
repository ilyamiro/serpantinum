import type {ReactNode} from 'react';

export default function BookmarkIcon({className}: {className: string}): ReactNode {
  return (
    <svg viewBox="0 0 24 24" className={className} aria-hidden="true">
      <path d="M7 3.5h10a1 1 0 011 1v16l-6-4.5-6 4.5v-16a1 1 0 011-1z" />
    </svg>
  );
}
