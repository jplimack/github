# helm-lint

Reusable workflow: lint Helm charts with five checks in parallel, each from an official container image pinned by digest (see [run-tool](run-tool.md)).

File: [`.github/workflows/helm-lint.yaml`](../.github/workflows/helm-lint.yaml)

## Usage

```yaml
permissions:
  contents: read
jobs:
  helm:
    uses: jplimack/github/.github/workflows/helm-lint.yaml@v1
    with:
      charts-dir: deploy/charts
      kubernetes-version: 1.33.0
      kube-linter-config: .kube-linter.yaml
```

## Inputs and outputs

| Name | Kind | Default | Meaning |
|---|---|---|---|
| `runs-on` | input | `ubuntu-latest` | Runner label. See [runners](runners.md). |
| `charts-dir` | input | `charts` | Searched for any directory holding `Chart.yaml`. No charts means the workflow does nothing. |
| `checks` | input | all five | Comma list from `lint`, `kubeconform`, `kube-linter`, `ct`, `helm-docs`. |
| `kubernetes-version` | input | `1.33.0` | Version kubeconform validates against. |
| `kube-linter-config` | input | empty | kube-linter config in the caller repo; empty uses its defaults. |
| `fail-on-findings` | input | `true` | `false` reports through the output only. |
| `has-findings` | output | | `true` when any check reported findings. |

## The checks

| Check | Runs | Image |
|---|---|---|
| `lint` | `helm lint --strict` | `alpine/helm` |
| `kubeconform` | `helm template` into a throwaway directory, then `kubeconform -strict` against the Kubernetes version (needs network for schemas) | `alpine/helm`, `yannh/kubeconform` |
| `kube-linter` | `kube-linter lint <chart>` | `stackrox/kube-linter` |
| `ct` | `ct lint --charts <chart>` (no maintainer or version-bump checks, which need a remote) | `helmpack/chart-testing` |
| `helm-docs` | regenerate the chart README and fail if it differs from what is committed | `jnorwood/helm-docs` |

Tool exit 1 is a finding; any other failure (image pull, crash) fails the job, so infrastructure problems are never reported as findings. Images live in [`tools/images.lock`](../tools/images.lock).

## How it is tested

`tests/helm-lint/test.sh` runs the helper against a fake `run-tool` (check selection, chart discovery, the exact arguments, exit-code mapping). [`test-helm-lint.yaml`](../.github/workflows/test-helm-lint.yaml) runs all five checks on a good chart, which must pass, and `helm lint` on a chart missing its version with `fail-on-findings: false`, asserting the findings are reported.
