FROM node:22-bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends \
      git ca-certificates chromium fonts-liberation \
 && rm -rf /var/lib/apt/lists/* \
 && ln -s /usr/bin/chromium /usr/bin/google-chrome
COPY --from=ghcr.io/astral-sh/uv:latest /uv /usr/local/bin/uv

ENV UV_PYTHON_INSTALL_DIR=/opt/python \
    UV_PYTHON=3.12 \
    MUSE_CONNECT_DATA_DIR=/data \
    MUSE2GATE_LANGUAGE=id

RUN git clone --depth 1 https://github.com/h4rcakedv/muse2gate.git /app
WORKDIR /app
RUN cd web && npm ci && npm run build
RUN uv sync --no-dev

CMD ["sh", "-c", "exec /app/.venv/bin/muse2gate run --host 0.0.0.0 --port ${PORT:-8080}"]
