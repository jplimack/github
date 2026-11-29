---
id: E-001
title: Walking skeleton: one workflow and one action through the whole pipeline
state: active
project: github
implements: []
---

## Outcome
A PR that adds a reusable Go CI workflow and a composite action is linted, tested, merged and released, and a test caller uses it at its floating tag.

## Proven when
A caller test workflow runs go-ci at the released @vX tag on ubuntu-latest and ubicloud-standard-2.
