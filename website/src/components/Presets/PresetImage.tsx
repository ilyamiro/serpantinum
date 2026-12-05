import {useEffect, useState, type ImgHTMLAttributes, type ReactNode, type SyntheticEvent} from 'react';
import {
  imageAttrs,
  markProxyFailed,
  markProxySuccess,
  rememberImageRatio,
  rememberLoadedThumb,
  type ImageVariant,
} from './media';

type FetchPriority = 'high' | 'low' | 'auto';

interface Props extends Omit<ImgHTMLAttributes<HTMLImageElement>, 'src' | 'srcSet' | 'sizes' | 'fetchPriority'> {
  src: string;
  variant: ImageVariant;
  fetchPriority?: FetchPriority;
  onRatio?: (ratio: number) => void;
}

export default function PresetImage({
  src,
  variant,
  fetchPriority,
  onRatio,
  onLoad,
  onError,
  decoding = 'async',
  ...rest
}: Props): ReactNode {
  const [fallback, setFallback] = useState(false);

  useEffect(() => {
    setFallback(false);
  }, [src, variant]);

  const attrs = fallback ? {src} : imageAttrs(src, variant);
  const proxied = attrs.src !== src;

  const handleLoad = (event: SyntheticEvent<HTMLImageElement>) => {
    const el = event.currentTarget;
    if (proxied) markProxySuccess();
    if (el.naturalWidth > 0 && el.naturalHeight > 0) {
      rememberImageRatio(src, el.naturalWidth, el.naturalHeight);
      if (variant !== 'detail') {
        rememberLoadedThumb(src, el.currentSrc || attrs.src);
      }
      onRatio?.(el.naturalWidth / el.naturalHeight);
    }
    onLoad?.(event);
  };

  const handleError = (event: SyntheticEvent<HTMLImageElement>) => {
    if (proxied && !fallback) {
      markProxyFailed(src);
      setFallback(true);
      return;
    }
    onError?.(event);
  };

  const priorityProps = fetchPriority ? ({fetchPriority} as Record<string, string>) : undefined;

  return (
    <img
      {...rest}
      {...priorityProps}
      src={attrs.src}
      srcSet={attrs.srcSet}
      sizes={attrs.sizes}
      decoding={decoding}
      onLoad={handleLoad}
      onError={handleError}
    />
  );
}
