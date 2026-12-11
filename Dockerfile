FROM python:3.14-slim-trixie AS builder

COPY --from=ghcr.io/astral-sh/uv:0.11.17 /uv /uvx /bin/

WORKDIR /app
COPY pyproject.toml uv.lock ./

ARG DEV=false
# avoid symlinks that break when copying the venv between stages
ENV UV_LINK_MODE=copy
# install outside /app so a local volume mount can't shadow the venv
ENV UV_PROJECT_ENVIRONMENT=/opt/venv
RUN if [ "$DEV" = "true" ]; then \
      uv sync --locked; \
    else \
      uv sync --locked --no-dev; \
    fi

FROM python:3.14-slim-trixie AS final

# Debian security fixes the base image has not been rebuilt with yet, and no
# pip: the app runs from /opt/venv, and the base image's own pip carries
# vendored urllib3/msgpack/setuptools copies that scanners flag (and that
# nothing here uses).
#
# DEBIAN_UPDATES is echoed in the RUN, so changing its date rebuilds this layer
# even under a layer cache: set it to the day a scan flags a Debian package
# (glibc 2.41-12+deb13u6, 2026-12-11).
ARG DEBIAN_UPDATES=2026-12-11
# hadolint ignore=DL3005
RUN echo "Debian updates as of ${DEBIAN_UPDATES}" \
    && apt-get update \
    && apt-get upgrade -y --no-install-recommends \
    && rm -rf /var/lib/apt/lists/* \
    && pip uninstall -y pip

ENV PYTHONDONTWRITEBYTECODE=1
ENV PYTHONUNBUFFERED=1

WORKDIR /app
COPY --from=builder /opt/venv /opt/venv
COPY . /app

# venv binaries first so `python` resolves to the synced environment
ENV PATH="/opt/venv/bin:${PATH}"

CMD ["python", "main.py"]
