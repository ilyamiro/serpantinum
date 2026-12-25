import type {ReactNode} from 'react';
import styles from '@site/src/components/Presets/styles.module.css';

export default function LoadFailed({retry}: {retry: () => void}): ReactNode {
  return (
    <div className={styles.state}>
      <p className={styles.stateTitle}>Could not load the plugins</p>
      <p>Check your connection and try again.</p>
      <button type="button" className={styles.button} onClick={retry}>
        Try again
      </button>
    </div>
  );
}
