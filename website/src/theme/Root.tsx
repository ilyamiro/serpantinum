import React, {type ReactNode} from 'react';
import Garland from '@site/src/components/Garland';
import {FESTIVE} from '@site/src/festive';

export default function Root({children}: {children: ReactNode}): ReactNode {
  return (
    <>
      {children}
      {FESTIVE && <Garland />}
    </>
  );
}
