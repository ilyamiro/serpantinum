import React, {type ReactNode} from 'react';
import Content from '@theme-original/Navbar/Content';
import type ContentType from '@theme/Navbar/Content';
import type {WrapperProps} from '@docusaurus/types';
import Head from '@docusaurus/Head';
import Garland from '@site/src/components/Garland';
import {FESTIVE} from '@site/src/festive';

type Props = WrapperProps<typeof ContentType>;

export default function ContentWrapper(props: Props): ReactNode {
  return (
    <>
      {FESTIVE && (
        <>
          <Head>
            <html data-festive="true" />
          </Head>
          <Garland />
        </>
      )}
      <Content {...props} />
    </>
  );
}
