# Development stage
FROM elixir:1.15-alpine AS development

RUN apk add --no-cache \
    build-base \
    git \
    python3 \
    curl \
    bash \
    openssl-dev \
    nodejs \
    npm \
    inotify-tools \
    ffmpeg \
    imagemagick \
    postgresql-client

RUN mix local.hex --force && \
    mix local.rebar --force

WORKDIR /app

ENV MIX_ENV=dev

# Copy mix files and install dependencies
COPY mix.exs mix.lock ./
RUN mix deps.get --force
RUN mix deps.compile

# Copy the rest of the application
COPY . .

EXPOSE 4000

CMD ["mix", "phx.server"]

# Builder stage for production
FROM elixir:1.15-alpine AS builder

# Install build dependencies
RUN apk add --no-cache \
    build-base \
    git \
    python3 \
    curl \
    bash \
    openssl-dev \
    nodejs \
    npm

# Install hex and rebar
RUN mix local.hex --force && \
    mix local.rebar --force

WORKDIR /app

# Set build environment
ENV MIX_ENV=prod

# Install dependencies
COPY mix.exs mix.lock ./
RUN mix deps.get --only prod --force
RUN mix deps.compile

# Copy application files
COPY config config/
COPY lib lib/
COPY priv priv/
COPY assets assets/

# Compile assets (Phoenix 1.8 uses esbuild and tailwind, no npm needed)
RUN mix assets.deploy

# Compile the application
RUN mix compile

# Build release
RUN mix release

# Production stage
FROM alpine:3.18 AS production

RUN apk add --no-cache \
    bash \
    openssl \
    libgcc \
    libstdc++ \
    ncurses-libs \
    ffmpeg \
    imagemagick

WORKDIR /app

# Copy the release from builder stage
COPY --from=builder /app/_build/prod/rel/video_clipper ./

ENV HOME=/app
ENV PORT=4000

EXPOSE 4000

CMD ["bin/video_clipper", "start"]