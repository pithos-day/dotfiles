import { readFileSync } from 'node:fs';
import type { Plugin } from 'vite';

/**
 * ライセンス表記をビルド成果物と一緒に配布する Vite plugin。
 * vite.config.ts（Astro なら astro.config.mjs の vite.plugins）の plugins に足す。
 */
export function emitLicenseFiles(): Plugin {
  return {
    name: 'emit-license-files',
    apply: 'build',
    generateBundle() {
      for (const fileName of ['LICENSE', 'THIRD_PARTY_NOTICES.txt']) {
        this.emitFile({ type: 'asset', fileName, source: readFileSync(fileName, 'utf8') });
      }
    },
  };
}
