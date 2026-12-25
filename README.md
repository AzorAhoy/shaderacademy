"# shaderacademy" 
FOR SELF-STUDY ONLY

## Coordinate reference

See [3D axes and UV coordinate conventions](./COORDINATE_CONVENTIONS.md) for
Y-up geometry, per-face cube UVs, lathe unwrapping, and renderer-dependent settings.
Open the [interactive axes and UV explorer](./docs/coordinate-demo.html) locally
in a browser; it needs no dependencies or server. The notebook also includes
sandboxed interactive previews of this explorer and the
[ripple effect demo](./interactive/interact_5/wave-demo.html).
Open the [octave terrain explorer](./procedural_mountains/height_map_6/octave-demo.html)
to compare base, fine, and combined procedural noise heights.

## Rendering concepts

See [How a G-buffer Works](./g_buffer/README.md) for a step-by-step overview of
geometry buffers, deferred lighting, and the five G-buffer examples.

## Formatting shaders

After `npm ci`, use the project Prettier configuration to format GLSL and WGSL
with four-space indentation:

```powershell
npm run format:shaders
npm run format:shaders:check
npm exec -- prettier --write "interactive\interact_5\vert.glsl"
```

The check reports formatting differences without writing files. Existing
shaders have not been reformatted, so expect it to report differences.

For VS Code, install **Prettier - Code formatter** (`esbenp.prettier-vscode`).
In a trusted workspace, open a shader and choose **Format Document With... >
Prettier - Code formatter**. The workspace settings register both extensions;
they do not enable format on save.

## Syntax highlighting in VS Code

The local [Shader Academy extension](./tools/shader-highlighter/) highlights
GLSL directives and built-ins, WGSL attributes and types, and comments and
operators in both languages. Colors follow the active VS Code theme.

To try it without installing it, run this from the repository root. It opens an
Extension Development Host with the extension loaded:

```powershell
code --new-window --extensionDevelopmentPath="$PWD\tools\shader-highlighter" .
```

To use it in regular VS Code windows, package and install it locally:

```powershell
Push-Location tools\shader-highlighter
npx --yes @vscode/vsce package --allow-missing-repository --skip-license
code --install-extension .\shaderacademy-highlighter-0.1.0.vsix
Pop-Location
```

The packaging command must run in `tools\shader-highlighter`, not the repository
root. In Command Prompt, use `cd /d tools\shader-highlighter` instead of
`Push-Location`, and `cd /d ..\..` instead of `Pop-Location`.

If another extension already handles these files, use **Change Language Mode**
to select **GLSL (Shader Academy)** or **WGSL (Shader Academy)**.

## TiddlyWiki notebook

The [notebook](./notebook/) combines the project guides, glossary, reusable snippets,
and GLSL/TypeScript source into a searchable TiddlyWiki site.
Open **Glossary** to search term names and read matching definitions as you
type, or choose **Browse definitions by letter** on the notebook's Welcome page.

### Local editing

Requires Node.js 20 or newer. From the repository root:

```powershell
npm ci
npm run notebook:serve
```

Open <http://127.0.0.1:8080/>. New study notes are saved in
[notebook/tiddlers/](./notebook/tiddlers/). These notes are not published by default.
Stop the local server before importing or building again.

**Private notes must not be committed to a public repository.** Keep sensitive
notes outside the repository; the publication allowlist does not make tracked
files or Git history private.

Edit imported documentation and source in their original files. The importer
refreshes them on startup/build; editing imported tiddlers in the wiki does not
update the original files, and those edits will be overwritten on the next import.

### Build and publish

```powershell
npm run notebook:test
npm run notebook:build
```

This creates a self-contained `dist/index.html`. The
[GitHub Pages workflow](./.github/workflows/notebook-pages.yml) builds and publishes
it on pushes to the default branch, or when run manually on that branch.
In **Settings > Pages**, select **GitHub Actions** as the build source.
The deployment workflow reports the resulting Pages URL.

The published site does not save changes back to GitHub. Use the local editor
and commit authored tiddlers, or edit the source documents through the repository.
See the notebook's **Notebook Guide** tiddler for navigation and editing details.

### Approving public content

Only content explicitly listed in [public-content.json](./notebook/public-content.json)
is imported or published. New source files and study notes are excluded until approved.
The build uses an isolated notebook containing approved tiddlers and bundled runtime
plugins, not the entire local notebook.
It also rejects unexpected files in the publication output directory so they
cannot accidentally enter the Pages upload.

- Add reviewed source/document paths to `projectFiles`.
- Add reviewed `.tid` or `.json` note files to `notebookFiles`, with an exact list of
  the tiddler titles they contain.
- Tiddlers tagged `Private` or `Confidential`, and custom `$:/` system tiddlers,
  are rejected even if their file is listed. The three existing site settings
  are the only allowed authored system tiddlers.
- Review the complete contents, including metadata and embedded attachments,
  before approving or changing an approved file. Approval is not a secret scanner.
- Run tests and build, inspect the output, then commit only public content.

Previously published content or files in Git history remain accessible until
separately removed; this safeguard only controls future notebook builds.