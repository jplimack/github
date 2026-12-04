# Changelog

## [2.13.0](https://github.com/tx0tx/github/compare/v2.12.0...v2.13.0) (2026-12-04)


### Features

* check every real caller's inputs against the reusable workflows in CI ([85f764d](https://github.com/tx0tx/github/commit/85f764deb52f909ceb088c20b907b8b57074a052))

## [2.12.0](https://github.com/tx0tx/github/compare/v2.11.2...v2.12.0) (2026-12-04)


### Features

* **attest:** sign private repositories keyless through public Sigstore ([459ea92](https://github.com/tx0tx/github/commit/459ea929d257a26924381fc8ece0020bc82d4817))


### Bug Fixes

* **attest:** keep evidence content out of the public Rekor log on the keyless path ([5cb3830](https://github.com/tx0tx/github/commit/5cb3830b52283cf0f582eef63fb3c7fa518c6daa))

## [2.11.2](https://github.com/tx0tx/github/compare/v2.11.1...v2.11.2) (2026-12-03)


### Bug Fixes

* **evidence:** do not feed a failed branch-rules response to jq ([#87](https://github.com/tx0tx/github/issues/87)) ([9970f52](https://github.com/tx0tx/github/commit/9970f52d698fdf31a994f11618755b7fe0a3e7ad))

## [2.11.1](https://github.com/tx0tx/github/compare/v2.11.0...v2.11.1) (2026-12-03)


### Bug Fixes

* **vuln-scan:** leave the .jp self-checkout out of scans and SBOMs ([#85](https://github.com/tx0tx/github/issues/85)) ([2315969](https://github.com/tx0tx/github/commit/23159698f4f7af94a6d258d8b2fa3e36bb6fb4cb))

## [2.11.0](https://github.com/tx0tx/github/compare/v2.10.0...v2.11.0) (2026-12-03)


### Features

* add a Go Renovate preset ([5689392](https://github.com/tx0tx/github/commit/56893925998601cfd296fc8bf6112f4e91dca511))
* add dry-run to go-release and node-release ([ab984dc](https://github.com/tx0tx/github/commit/ab984dc363f6476dcd62bf073801c48e6146690a))
* keep Go toolchains on the latest patch and take a new minor only from go1.N.2 ([16d9df4](https://github.com/tx0tx/github/commit/16d9df4f197e7fe1c9d457ede18b3ea61f64cbad))
* let node-release pack with a command, release several tarballs and publish to GitHub Packages ([e4bc785](https://github.com/tx0tx/github/commit/e4bc78564337a06a0e06e2259aa23a59078a3036))


### Bug Fixes

* key the go-ci fuzz corpus cache on its content, not the run id ([5eca690](https://github.com/tx0tx/github/commit/5eca690a920194688b48c5d5fe5af942576c14f4))
* retry minting the release-please App token once before failing ([c40f524](https://github.com/tx0tx/github/commit/c40f5243b6200342212f549776ca9e4367915b70))
* **vuln-scan:** list the blocking findings and keep the report when the gate fails ([4b32d09](https://github.com/tx0tx/github/commit/4b32d09df8523e328a83a7b8d27af0073f2fb44d))

## [2.10.0](https://github.com/tx0tx/github/compare/v2.9.0...v2.10.0) (2026-12-02)


### Features

* add include to wait-for-checks and make its test wait for a fixture sibling only ([cf13871](https://github.com/tx0tx/github/commit/cf138712e1ad6131749cefd4e3a18317d55dbdb3))


### Bug Fixes

* allowlist only the workspace-root .jp, so a caller's nested .jp is still scanned ([3009ff2](https://github.com/tx0tx/github/commit/3009ff2b6cde2d01886e8990cabadfe717b0c519))
* keep lint's gitleaks scan out of the shared workflows' own .jp checkout ([a0ec804](https://github.com/tx0tx/github/commit/a0ec80438e6db411f1a3c20e3438d50ed67d88f4))

## [2.9.0](https://github.com/tx0tx/github/compare/v2.8.0...v2.9.0) (2026-12-02)


### Features

* add make-targets to node-ci ([ad9d276](https://github.com/tx0tx/github/commit/ad9d276ae36c466da2f4c659373bdeb8f283b687))
* add postgres-setup-command to go-ci ([18f1d20](https://github.com/tx0tx/github/commit/18f1d20356d3618715fb50fe6e3664709775f0a0))
* **release-please:** add releases-created and paths-released outputs ([4e4e08b](https://github.com/tx0tx/github/commit/4e4e08bf73681f53f6388d5c103657ab80d37d7e))


### Bug Fixes

* bump pnpm and the sbom fixture's lodash, and ignore the deliberately vulnerable fixture in OSV-Scanner ([344d61d](https://github.com/tx0tx/github/commit/344d61d2e57fc8c2aac9dc67463e2f95992eda7e))

## [2.8.0](https://github.com/tx0tx/github/compare/v2.7.0...v2.8.0) (2026-12-02)


### Features

* add setup-command to go-release and oci-publish, and go-version-file to oci-publish ([163b3b3](https://github.com/tx0tx/github/commit/163b3b3d066173f62b6960c1981a5533959b673c))


### Bug Fixes

* keep the archives of two go-release calls in one run apart ([10d963f](https://github.com/tx0tx/github/commit/10d963f38ea864fcc36a612e2e0c77ee576920e8))

## [2.7.0](https://github.com/tx0tx/github/compare/v2.6.0...v2.7.0) (2026-12-02)


### Features

* add reusable CodeQL workflow ([5f65129](https://github.com/tx0tx/github/commit/5f6512917957fee153924dcbc91737ea3ae5494b))
* add reusable dependency review workflow ([5c3d960](https://github.com/tx0tx/github/commit/5c3d9608d5868a525fe427b84f58a056d8468f51))
* add setup-command, test-env, per-package coverage, govulncheck-args and postgres to go-ci ([f26f00d](https://github.com/tx0tx/github/commit/f26f00d6587f30d1abf3c34f708259294dd7e5c6))
* add vuln-command to go-ci for projects that filter govulncheck findings ([1254c8d](https://github.com/tx0tx/github/commit/1254c8d274a1e090c1073436fccad26a821d323a))


### Bug Fixes

* make lint's gitleaks scan the pull request commits when changed-only is set ([2f9207c](https://github.com/tx0tx/github/commit/2f9207c20c15b548f17d7a62cf257a2896c268fa))
* pin node-setup's package manager installs with npm ci lockfiles ([3c5be04](https://github.com/tx0tx/github/commit/3c5be049700c47c2f87f05b4cb076d06c299a273))
* run codeql go analyses with autobuild, which is the only mode Go supports ([d080521](https://github.com/tx0tx/github/commit/d080521aa3d641f1fd8e77a0f0e59343031771e8))
* split codeql languages without a regex escape ([ce4b4ab](https://github.com/tx0tx/github/commit/ce4b4ab3c864f79a2790bf830146019e0d7a8edf))

## [2.6.0](https://github.com/tx0tx/github/compare/v2.5.0...v2.6.0) (2026-12-02)


### Features

* add reusable OpenSSF Scorecard workflow ([de5920c](https://github.com/tx0tx/github/commit/de5920c453c40c55678d22b6d70c233529070058))
* drop the ignored runs-on input from the scorecard workflow ([cc37cf6](https://github.com/tx0tx/github/commit/cc37cf6676331f4b70877057b5695d744f995657))


### Documentation

* list the scorecard test in the supply-chain shard ([6db935b](https://github.com/tx0tx/github/commit/6db935b91527f86230c5e71705934cee5ad7b508))

## [2.5.0](https://github.com/tx0tx/github/compare/v2.4.2...v2.5.0) (2026-11-30)


### Features

* move references to tx0tx/github and add a shared renovate preset ([#43](https://github.com/tx0tx/github/issues/43)) ([13868e8](https://github.com/tx0tx/github/commit/13868e8b5cd062db5efc65eb52a63c439eca2e24))


### Bug Fixes

* let oci-publish scan and sbom private images with the registry login ([#44](https://github.com/tx0tx/github/issues/44)) ([a007f75](https://github.com/tx0tx/github/commit/a007f759d623c0011a3d9f6eb359c8172f666358))

## [2.4.2](https://github.com/jplimack/github/compare/v2.4.1...v2.4.2) (2026-11-30)


### Bug Fixes

* fall back to the workflow token when the GitHub App key is missing ([9f7cf20](https://github.com/jplimack/github/commit/9f7cf2004536e9ed134154ee3089f88d542a4a90))

## [2.4.1](https://github.com/jplimack/github/compare/v2.4.0...v2.4.1) (2026-11-30)


### Bug Fixes

* grant contents write to the callers of release-please ([ed222ab](https://github.com/jplimack/github/commit/ed222abfd266418f98ebcd9d2535516b8730d020))
* let release-please open release PRs with the workflow's own token ([3d3155f](https://github.com/jplimack/github/commit/3d3155ff3dbf94928013704556774d690fadb97f))

## [2.4.0](https://github.com/jplimack/github/compare/v2.3.0...v2.4.0) (2026-11-30)


### Features

* add the go-module-provenance workflow ([acc5e90](https://github.com/jplimack/github/commit/acc5e90e839093ec99097f8735bba0f5aaa16e33))

## [2.3.0](https://github.com/jplimack/github/compare/v2.2.0...v2.3.0) (2026-11-30)


### Features

* let go-ci fuzz for up to two hours and expose the provenance bundle from attest ([cd3d129](https://github.com/jplimack/github/commit/cd3d129d423770411b6f1aff39c3527e975aa998))
* upload failing fuzz inputs from go-ci ([62cfc8f](https://github.com/jplimack/github/commit/62cfc8f96a33746121d3d9f22dd1b07477aaae39))

## [2.2.0](https://github.com/jplimack/github/compare/v2.1.1...v2.2.0) (2026-11-30)


### Features

* pretty-print go-ci test output with gotestsum, a job summary and annotations ([f0956ca](https://github.com/jplimack/github/commit/f0956cad49ff1acf5c4099eff9f6d7e2455b570f))

## [2.1.1](https://github.com/jplimack/github/compare/v2.1.0...v2.1.1) (2026-11-30)


### Documentation

* accept ADR-0004 to ADR-0007 and close the backlog with evidence ([0da8711](https://github.com/jplimack/github/commit/0da87110186518a6c8ec3e3073d1177b63af285b))
* record that the planned workflows are built and verified ([5dc732b](https://github.com/jplimack/github/commit/5dc732bab9a5639efaeb65ee8352bcb8696b5bd9))

## [2.1.0](https://github.com/jplimack/github/compare/v2.0.0...v2.1.0) (2026-11-30)


### Features

* add attest, evidence and verify-attestation, and the verify-attestations workflow ([6025c1d](https://github.com/jplimack/github/commit/6025c1de6668b7d1570617d0680497260724ee77))
* add go-release, node-release and rust-release and the release-artifacts action ([d4303f2](https://github.com/jplimack/github/commit/d4303f204ea0a843ae53d3f5b0f659f21fcc5ed7))
* add helm-lint and rust-ci workflows and the rust-setup action ([1348661](https://github.com/jplimack/github/commit/13486618d20a93a368f6c424cdb097c98ae91162))
* add pr-size and wait-for-checks workflows ([5172ff0](https://github.com/jplimack/github/commit/5172ff074540c116c1ea976a33e1bf1c5babb516))
* add the homebrew-release workflow ([06bb756](https://github.com/jplimack/github/commit/06bb7563a1f89d0d87c6d865139fb053b4db3b97))
* add the oci-publish workflow ([7bc063b](https://github.com/jplimack/github/commit/7bc063b6dbeb425b106acd17e64b4e497e55c9e1))


### Bug Fixes

* create the pack destination before npm pack ([9e00f60](https://github.com/jplimack/github/commit/9e00f602c36c88861f53362a07eca9111f4db260))
* keep pr-size's temp directory global for the exit trap ([05647c8](https://github.com/jplimack/github/commit/05647c84f288ff3a6dae99cdef88527902f1b0f1))

## [2.0.0](https://github.com/jplimack/github/compare/v1.0.0...v2.0.0) (2026-11-29)


### ⚠ BREAKING CHANGES

* .github/actions/resolve-go-version is removed. Use actions/setup-go with go-version-file instead.

### Features

* add actionlint workflow ([8123296](https://github.com/jplimack/github/commit/8123296dc9a17f8c676c5b04951824aad4321843))
* add conventional-commits workflow ([4990eca](https://github.com/jplimack/github/commit/4990ecab0c8e516970e2195469240292f5f52a87))
* add diff-stats and fetch-pr scripts ([e13d11a](https://github.com/jplimack/github/commit/e13d11a3c835c73108dc22d6f3eecb47383d558c))
* add lint workflow and build-inputs action ([4bdda80](https://github.com/jplimack/github/commit/4bdda80d5448336628d2338f3afe1536d042d8f4))
* add node-ci workflow and node-setup action ([760ccf1](https://github.com/jplimack/github/commit/760ccf1cc16cd261a20523b44d527fc7e43de34d))
* add pr-comment action ([290313d](https://github.com/jplimack/github/commit/290313d5f880d4e93c8f50e470c1dd6f3def18fe))
* add pr-labeler workflow ([0404e5f](https://github.com/jplimack/github/commit/0404e5fe0a23ff6873ca25cc64b38fd49c358421))
* add pr-labels script and default area map ([bb1d0e1](https://github.com/jplimack/github/commit/bb1d0e1ae1cb67552e287b4e53e7b40d3cf7a7d8))
* add release-please workflow and presets ([8325ced](https://github.com/jplimack/github/commit/8325ced4937b6a7e6364bfe7eb702757af4d4a90))
* add run-tool and tool-cache actions ([eca26a7](https://github.com/jplimack/github/commit/eca26a714231d78630114d7eb82ff4ee90428826))
* add self-checkout, sbom and vuln-scan actions ([48dfacd](https://github.com/jplimack/github/commit/48dfacdeb9a18d008113429d89c5e087c00d52a8))
* cache Playwright browsers with tool-cache in node-ci ([64cb420](https://github.com/jplimack/github/commit/64cb420255d1ca908ac05baa63ed8b81844c78ee))
* extend go-ci with fuzz, integration and e2e stages ([806e231](https://github.com/jplimack/github/commit/806e23107ba70226e5ced2ea4a6a2b7b1f57fde3))
* remove the resolve-go-version action ([4a731df](https://github.com/jplimack/github/commit/4a731dfbb85e11dbff45cab5ffd61787e0f14ffa))


### Bug Fixes

* give the pnpm fixture a dependency so its store exists ([17ced22](https://github.com/jplimack/github/commit/17ced22acbd4827f7f415e3ac720900b43e7b99f))
* install pnpm at the declared version before setup-node probes its store ([73f2fd8](https://github.com/jplimack/github/commit/73f2fd8d87b94f3117d4d895f1bfd9a9ff820549))
* keep run-tool docker flags out of the tool arguments ([c58792b](https://github.com/jplimack/github/commit/c58792bf8f4c2acbe9c789fd2b020604f1a6796f))
* keep the run-tool temp log path global for the exit trap ([f84cc3c](https://github.com/jplimack/github/commit/f84cc3ceac4ae204be9365bbf4aefe5130cc0a74))
* report lint findings without matrix-named job outputs ([9d54e14](https://github.com/jplimack/github/commit/9d54e140c4149a55dbb719230931fbde9208af54))


### Documentation

* add efficiency rule and api-budget action ([55b9d55](https://github.com/jplimack/github/commit/55b9d55333c5bb35b315dc8853b13766cfd9e2fa))
* codify DRY, SLSA attestation and small-PR rules ([a65fb21](https://github.com/jplimack/github/commit/a65fb21a28e39ec49dc25c7ab5b079ed104a5d81))
* record spike S-1 result in ADR-0005 ([47191c2](https://github.com/jplimack/github/commit/47191c22162394171fb468ad1e37baba76b7c872))

## 1.0.0 (2026-11-29)


### Features

* add go-ci workflow, resolve-go-version action, release train and repo CI ([45909af](https://github.com/jplimack/github/commit/45909af20679b6881da703f8d947f51d889e4930))
