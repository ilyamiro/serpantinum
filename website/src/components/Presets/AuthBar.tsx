import type {ReactNode} from 'react';
import Link from '@docusaurus/Link';
import type {SessionState} from './api';
import {avatarUrl} from './media';
import styles from './styles.module.css';

interface Props {
  session: SessionState;
  showUpload?: boolean;
}

export default function AuthBar({session, showUpload = true}: Props): ReactNode {
  if (!session.ready) {
    return <div className={styles.authBar} />;
  }
  return (
    <div className={styles.authBar}>
      {showUpload && (
        <Link to="/presets/upload" className={styles.button}>
          Share a preset
        </Link>
      )}
      {session.signedIn && session.me ? (
        <>
          <span className={styles.userChip}>
            <img src={avatarUrl(session.me.avatar, 48)} alt="" width={20} height={20} decoding="async" className={styles.avatar} />
            {session.me.login}
          </span>
          <button type="button" className={styles.button} onClick={() => void session.signOut()}>
            Sign out
          </button>
        </>
      ) : (
        <button type="button" className={styles.buttonPrimary} onClick={session.signIn}>
          Sign in with GitHub
        </button>
      )}
    </div>
  );
}
