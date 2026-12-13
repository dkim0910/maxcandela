// ESLint flat config. `next lint` was removed in Next 16, so linting runs
// through the ESLint CLI (`npm run lint` → `eslint .`), per
// node_modules/next/dist/docs/01-app/03-api-reference/05-config/03-eslint.md.
//
// ESLint is held at 9: eslint-plugin-react, -import and -jsx-a11y (pulled in
// by eslint-config-next) declare peer support only up to ESLint 9.
import { defineConfig, globalIgnores } from 'eslint/config';
import nextVitals from 'eslint-config-next/core-web-vitals';
import nextTs from 'eslint-config-next/typescript';

export default defineConfig([
  ...nextVitals,
  ...nextTs,
  {
    // next/image's optimizer does not exist under `output: 'export'`; the
    // site hand-rolls srcset/width/height instead (scripts/optimize-web-images.sh).
    rules: { '@next/next/no-img-element': 'off' },
  },
  globalIgnores(['.next/**', 'out/**', 'build/**', 'next-env.d.ts']),
]);
