# Release policy

Every push to `main` must include a public npm release of `visual-terminal-code` built from the same commit. Treat a request to push to `main` as authorization to publish the matching npm release.

1. Choose an unused npm version. Update `package.json`, regenerate `package-lock.json`, and update the launcher and embedded app versions in `code.sh`.
2. Run `./release.sh --check` and resolve any failures before pushing the release commit to `main`.
3. Publish from that commit with `./release.sh --publish` using `NPM_TOKEN` from the environment.
4. Wait for npm processing to finish. Verify that the release is public and that a clean npm install reports the expected version with `vtcode --version`.

The push and release are complete once both GitHub and npm are verified. If a blocker prevents publishing, report it and give the current release status. Keep credentials out of repository files and logs.
