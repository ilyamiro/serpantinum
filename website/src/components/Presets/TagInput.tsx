import {useState, type KeyboardEvent, type ReactNode} from 'react';
import {MAX_TAGS, normalizeTag, type TagCount} from './api';
import styles from './styles.module.css';

interface Props {
  tags: string[];
  onChange: (tags: string[]) => void;
  known: TagCount[];
}

export default function TagInput({tags, onChange, known}: Props): ReactNode {
  const [draft, setDraft] = useState('');
  const full = tags.length >= MAX_TAGS;
  const prefix = draft.trim().toLowerCase().replace(/\s+/g, '-');
  const suggestions =
    prefix && !full
      ? known.filter((entry) => entry.tag.startsWith(prefix) && !tags.includes(entry.tag)).slice(0, 6)
      : [];

  const add = (raw: string) => {
    const tag = normalizeTag(raw);
    if (tag && !tags.includes(tag) && tags.length < MAX_TAGS) {
      onChange([...tags, tag]);
    }
    setDraft('');
  };

  const onInputChange = (value: string) => {
    if (!value.includes(',')) {
      setDraft(value);
      return;
    }
    const parts = value.split(',');
    const next = [...tags];
    for (const part of parts.slice(0, -1)) {
      const tag = normalizeTag(part);
      if (tag && !next.includes(tag) && next.length < MAX_TAGS) {
        next.push(tag);
      }
    }
    if (next.length !== tags.length) onChange(next);
    setDraft(next.length >= MAX_TAGS ? '' : parts[parts.length - 1]);
  };

  const onKeyDown = (event: KeyboardEvent<HTMLInputElement>) => {
    if (event.key === 'Enter' || event.key === ',') {
      event.preventDefault();
      add(draft);
    } else if (event.key === 'Backspace' && !draft && tags.length > 0) {
      onChange(tags.slice(0, -1));
    }
  };

  return (
    <div className={styles.tagInputWrap}>
      <div className={styles.tagInput}>
        {tags.map((tag) => (
          <span key={tag} className={styles.tagToken}>
            {tag}
            <button
              type="button"
              className={styles.tagRemove}
              aria-label={`Remove ${tag}`}
              onClick={() => onChange(tags.filter((entry) => entry !== tag))}>
              &times;
            </button>
          </span>
        ))}
        <input
          className={styles.tagField}
          value={draft}
          disabled={full}
          maxLength={40}
          placeholder={tags.length ? '' : 'Type a tag and press Enter'}
          aria-label="Add a tag"
          onChange={(event) => onInputChange(event.target.value)}
          onKeyDown={onKeyDown}
          onBlur={() => draft && add(draft)}
        />
        <span className={styles.tagCount}>
          {tags.length}/{MAX_TAGS}
        </span>
      </div>
      {suggestions.length > 0 && (
        <div className={styles.tagSuggestions}>
          {suggestions.map((entry) => (
            <button
              key={entry.tag}
              type="button"
              className={styles.chip}
              onMouseDown={(event) => event.preventDefault()}
              onClick={() => add(entry.tag)}>
              {entry.tag} <span className={styles.chipCount}>{entry.count}</span>
            </button>
          ))}
        </div>
      )}
    </div>
  );
}
