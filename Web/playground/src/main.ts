// The page's script: Web/playground/build.sh bundles this file and what it imports into
// ../playground.js, which ../index.html loads as a module. (On the site this page came
// from, it was the page's own <script> block.)

import { initPlayground } from './page.ts';

initPlayground();
