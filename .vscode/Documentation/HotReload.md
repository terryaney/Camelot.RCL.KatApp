# RCL KatApp TypeScript Hot Reload (with .ts breakpoints)

Debug profile for a client site (for example Nexgen) that recompiles the RCL KatApp TypeScript while the site runs, and lets you set breakpoints in the `.ts` source from Chrome.

It is "hot reload" in the loose sense: a `.ts` edit recompiles `KatApp.js` automatically, but you refresh the browser to pick it up. Nothing updates in place.

## How it works

- The normal RCL build (`tsconfig.json`) has `sourceMap: false`, so the standard output has no map and the browser never asks for one.
- `src/tsconfig.debug.json` extends `tsconfig.json` and only turns on `sourceMap`. It is used only by this debug profile.
- `Core/src/typescript/ts.watch.js` reads the optional `TSC_CONFIG` environment variable (default `tsconfig.json`) to choose which tsconfig the watcher compiles.
- The map's sources resolve to `/_content/typescript/...` on the site, which does not exist, so the launch config uses `pathMapping` to point Chrome at the RCL files on disk.
- When the session ends, `.vscode/rcl-tsc-cleanup.ps1` removes the `//# sourceMappingURL` line from `KatApp.js` and deletes the `.map` files, so the working tree is a normal build again. If VS Code is closed without stopping the session, the cleanup does not run.

## Files that live in the RCL (shared, do not copy into clients)

| File | Purpose |
| --- | --- |
| `src/tsconfig.debug.json` | Source map enabled, everything else inherited |
| `.vscode/rcl-tsc-cleanup.ps1` | Strips the map reference and deletes `.map` files after debugging |
| `.gitignore` | Ignores `src/wwwroot/js/*.map` |
| `../Core/src/typescript/ts.watch.js` | Honors `TSC_CONFIG` |

## Client project requirements

- A multi-root workspace that includes the RCL folder named exactly `RCL.KatApp` (the tasks use `${workspaceFolder:RCL.KatApp}`).
- The client references the RCL as a project reference, so its static files are served from `/_content/RCL.KatApp/`.
- The layout loads `~/_content/RCL.KatApp/js/KatApp.js` (the non-minified file), not `katapp.min.js`.
- The client csproj has a `Debug.TSC` configuration. Building with it triggers the RCL `CompileTypeScript` target.
- `Chrome` is the browser used for debugging (`debugWithChrome`).

## Client `.vscode/tasks.json`

The client needs an input named `projectFile` that resolves to its csproj. Add these tasks (all hidden):

```jsonc
{
	"label": "debug.tsc",
	"hide": true,
	"dependsOrder": "sequence",
	"dependsOn": [ "rcl-tsc map", "debug - dotnet", "rcl-tsc" ]
},
{
	"label": "debug - dotnet",
	"hide": true,
	"command": "dotnet",
	"type": "process",
	"presentation": { "clear": true },
	"args": [
		"build", "${input:projectFile}",
		"-c", "Debug.TSC",
		"/property:GenerateFullPaths=true",
		"/consoleloggerparameters:NoSummary"
	],
	"problemMatcher": "$msCompile"
},
{
	// Watcher: recompiles with the debug tsconfig and runs the post-build script
	"label": "rcl-tsc",
	"hide": true,
	"type": "shell",
	"command": "node",
	"args": [
		"${workspaceFolder:RCL.KatApp}/../Core/src/typescript/ts.watch.js",
		"${workspaceFolder:RCL.KatApp}/src",
		"||", "echo", "0"
	],
	"options": {
		"env": { "TSC_CONFIG": "tsconfig.debug.json", "SKIP_GITCONFIG": "true" }
	},
	"problemMatcher": [
		{
			"owner": "typescript",
			"pattern": [ { "regexp": "^(.*)$", "file": 1, "location": 2, "message": 3 } ],
			"background": {
				"activeOnStart": true,
				"beginsPattern": "Running TypeScript post-build",
				"endsPattern": "TypeScript post-build script completed"
			}
		}
	],
	"isBackground": true,
	"presentation": {
		"reveal": "always", "panel": "dedicated", "showReuseMessage": false,
		"clear": true, "revealProblems": "always", "close": true
	}
},
{
	// One-shot compile so the .map exists before the site is built and started
	"label": "rcl-tsc map",
	"hide": true,
	"type": "shell",
	"command": "tsc",
	"args": [ "--project", "tsconfig.debug.json" ],
	"options": {
		"cwd": "${workspaceFolder:RCL.KatApp}/src",
		"env": { "SKIP_GITCONFIG": "true" }
	},
	"problemMatcher": []
},
{
	"label": "rcl-tsc cleanup",
	"hide": true,
	"type": "shell",
	"command": "pwsh",
	"args": [ "-NoProfile", "-File", "${workspaceFolder:RCL.KatApp}\\.vscode\\rcl-tsc-cleanup.ps1" ],
	"problemMatcher": []
},
{
	"label": "post.debug",
	"hide": true,
	"dependsOrder": "sequence",
	"dependsOn": [ "post.debug.tsc", "rcl-tsc cleanup" ],
	"problemMatcher": []
},
{
	// Stops the watcher started by rcl-tsc (it writes its PID next to ts.watch.js)
	"label": "post.debug.tsc",
	"hide": true,
	"type": "shell",
	"command": "pwsh",
	"args": [
		"-Command",
		"if (Test-Path \"./ts.watch.pid\") { Get-Content \"./ts.watch.pid\" | ForEach-Object { Stop-Process -Id $_ -Force -ErrorAction Ignore }; Remove-Item \"./ts.watch.pid\" }"
	],
	"options": {
		"cwd": "${workspaceFolder:RCL.KatApp}/../Core/src/typescript",
		"env": { "SKIP_GITCONFIG": "true" }
	},
	"problemMatcher": [],
	"presentation": { "reveal": "always", "panel": "dedicated", "showReuseMessage": false, "clear": true, "close": true }
}
```

## Client `.vscode/launch.json`

Copy the client's normal Chrome profile and change `preLaunchTask`, add `postDebugTask`, and add `pathMapping`. The `pathMapping` paths are relative to the client's `${workspaceFolder}`; adjust the `../` count to reach the RCL folder.

```jsonc
{
	"name": "Site with Chrome (with RCL KatApp Hot Reload)",
	"type": "coreclr",
	"request": "launch",
	"preLaunchTask": "debug.tsc",
	"postDebugTask": "post.debug",
	"program": "${workspaceFolder}/bin/Debug/net10.0/<Client>.dll",
	"args": [],
	"cwd": "${workspaceFolder}",
	"stopAtEntry": false,
	"serverReadyAction": {
		"action": "debugWithChrome",
		"pathMapping": {
			"/_content/RCL.KatApp": "${workspaceFolder}/../../../RCL/KatApp/src/wwwroot",
			"/_content/typescript": "${workspaceFolder}/../../../RCL/KatApp/src/typescript"
		},
		"pattern": "\\bNow listening on:\\s+(https?://\\S+)",
		"uriFormat": "%s/<client start page>",
		"killOnServerStop": true
	},
	"launchSettingsProfile": "<client launch profile>"
}
```

## Using it

1. Pick the profile and press F5. Order: one-shot map compile, `Debug.TSC` build, watcher, site start, Chrome opens.
2. Set breakpoints in `src/typescript/*.ts`.
3. Edit a `.ts` file, wait for the watcher's "post-build script completed" message, refresh the browser.
4. Stop debugging. The watcher stops and `KatApp.js` and the `.map` files are cleaned up.

## Caveats

- `katapp.min.js`, the `.d.ts` output, `RCL.generated.js` and the `test` copy are not rebuilt by the watcher. If you changed `.ts` files during the session, run the **Typescript RCL KatApp** task before committing.
- The compiler writes `katapp.js.map` (lowercase) while the file on disk is `KatApp.js`. Windows treats these as the same file; verify the map request returns 200 in DevTools Network.
- ASP.NET may only serve RCL static files that existed at build time. The one-shot `rcl-tsc map` task exists so the `.map` is present before the site starts.
- Do not commit `KatApp.js` while a debug session is running (it contains the `sourceMappingURL` line).
