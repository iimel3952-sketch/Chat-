# Chat

Owner Jayden Imel, Palmy Flask Business

A Next.js App Router starter for a cloud-synced messaging app, with a responsive dark workspace, Supabase schema, and an Electron desktop shell.

## Release

- [Releases](https://github.com/iimel3952-sketch/Chat-/releases)
- [v0.1.0-alpha.1 prerelease](https://github.com/iimel3952-sketch/Chat-/releases/tag/v0.1.0-alpha.1)

 ## Requirements

- Node.js 22 or newer
- npm
- A Supabase project for authentication, database, realtime, and storage

## Run locally

```sh
npm ci
cp .env.example .env.local
npm run dev
```

Set `NEXT_PUBLIC_SUPABASE_URL` and `NEXT_PUBLIC_SUPABASE_ANON_KEY` in `.env.local` to connect Supabase. Without them, the workspace renders in preview mode. Apply `supabase/migrations/0001_initial_schema.sql` in the Supabase SQL Editor or with the Supabase CLI.

For browser-only development, run `npm run dev:web`. The desktop command runs the Next.js dev server and Electron together.

## Desktop builds

Build on the matching operating system:

```sh
npm run dist:win
npm run dist:mac
npm run dist:linux
```

Artifacts are written to `release/`: Windows NSIS installer and portable executable, macOS DMG and ZIP, and Linux AppImage, DEB, and tar.gz. Desktop packages load the static Next.js export. Set Supabase environment variables before building if the packaged client should connect to your project.

Push a prerelease tag such as `v0.1.0-alpha.1` to trigger `.github/workflows/release.yml` and publish a GitHub prerelease. Push a stable tag such as `v0.1.0` to publish a regular GitHub release. Both build Windows, macOS, and Linux installers. The initial workflow packages are unsigned; macOS notarization and Windows code signing require signing credentials configured as repository secrets.

## Current scope

This repository contains the Phase 1 database foundation and a preview UI shell. OTP authentication, live message delivery, media workflows, stories, and bot endpoints are not implemented yet.

Typing indicators should use Supabase Realtime Presence or Broadcast rather than persistent database rows. `public.cleanup_expired_content()` physically removes expired stories and messages; schedule it with Supabase Cron for periodic cleanup. Story media objects should also be deleted from Storage when their story rows expire.
