FROM alpine@sha256:469c9ea410b9215eaee7976ba6c0639039b444be8e5d638f7abbada189971eb2
LABEL org.opencontainers.image.source="https://github.com/tx0tx/github"
COPY hello.txt /hello.txt
# Written by the test's setup-command; the build fails without it.
COPY generated.txt /generated.txt
USER 65534:65534
CMD ["cat", "/hello.txt"]
