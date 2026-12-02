# Targets for the make-targets input of node-ci.
.PHONY: check toolchain

check:
	mkdir -p bin && echo tool > bin/tool
	node -e "process.exit(0)"

toolchain:
	node --version
	test -f package.json
