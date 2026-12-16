#!/usr/bin/env node
// check-repo-layout — the repo-reorg guard (docs/features/repo-reorg/PLAN.md, Task 1).
//
// Exits 0 when the layout matches the stage(s) asked for; otherwise prints each offending
// file:line and exits 1. No stage flag → usage, exit 2.
//
//   node scripts/check-repo-layout.mjs --client   # client/ gone from the repo and its config
//   node scripts/check-repo-layout.mjs --server   # the API lives at packages/server
//   node scripts/check-repo-layout.mjs --iphone   # the iPhone app lives at packages/iphone
//   node scripts/check-repo-layout.mjs --all      # all three, plus the docs set
//
// Run from the repo root. Only tracked files are read.

import { execFileSync } from 'node:child_process'
import { readFileSync } from 'node:fs'

const SELF = 'scripts/check-repo-layout.mjs'

const USAGE = `usage: node ${SELF} [--client] [--server] [--iphone] [--all]
  --client  no client/ in the repo, and no config file names it
  --server  no server/ in the repo, packages/server tracked, no config file names the old path
  --iphone  no iphone/ in the repo, packages/iphone tracked, no config file names the old path
  --all     all three, and the docs set names neither old server/ nor iphone/ path`

// Old-path patterns for an app that moved under packages/ (PLAN.md Task 1 — exact).
const oldPath = (X) => [
  new RegExp(`(?<![\\w./-])${X}/`),                 // server/src, "iphone/MakeReady"
  new RegExp(`/www/makeready/${X}/`),               // absolute paths
  new RegExp(`(?<![\\w.:-])/${X}/`),                // repo-rooted "/iphone/MakeReady"
  new RegExp(`(--workspace=|--prefix |context: |working-directory: |cwd: |cd )${X}\\b(?!/)`),
]

// The web app's markers in the config set — plain substrings.
const CLIENT_MARKERS = ['client/', '--workspace=client', 'context: client', 'working-directory: client', 'cwd: client']

// Every path below is repo-relative, so work from the repo root wherever this was started
// (builder's verifier runs it from packages/server).
process.chdir(execFileSync('git', ['rev-parse', '--show-toplevel'], { encoding: 'utf8' }).trim())

const git = (...args) =>
  execFileSync('git', args, { encoding: 'utf8', maxBuffer: 64 * 1024 * 1024 })
    .split('\n')
    .filter(Boolean)

const tracked = (pathspec) => git('ls-files', '--', pathspec)

function configSet() {
  const files = git(
    'ls-files', '--',
    '.github/workflows/*.yml',
    'docker-compose.yml',
    'docker-compose.override.yml',
    'package.json',
    '.railwayignore',
    '.gitignore',
    '.claude/builder.md',
    'run-iphone.sh',
    'scripts/*',
  )
  return files.filter((f) => f !== SELF && (!f.startsWith('scripts/') || !f.slice('scripts/'.length).includes('/')))
}

function docsSet() {
  const files = git(
    'ls-files', '--',
    '.claude/CLAUDE.md',
    '.claude/commands',
    '.claude/skills',
    '.claude/scripts',
    'README.md',
    'GETTING_STARTED.md',
    '.project/ACTIVITIES.md', // the rest of .project/ is a generic template kit (app/client, app/server)
    'docs/ui2',
    'docs/features',
  )
  return files.filter((f) => {
    if (!f.startsWith('docs/features/')) return true
    const parts = f.split('/') // docs, features, <name>, <file>
    if (parts.length !== 4) return false
    if (parts[2] === '_archive' || parts[2] === 'repo-reorg') return false
    return ['SPEC.md', 'PLAN.md', 'PROGRAM.md'].includes(parts[3])
  })
}

function readLines(file) {
  let text
  try {
    text = readFileSync(file, 'utf8')
  } catch {
    return [] // a tracked symlink whose target is gone, or a file deleted but not yet staged
  }
  if (text.includes('\0')) return [] // binary
  return text.split('\n')
}

function scan(files, test, label, out) {
  for (const file of files) {
    readLines(file).forEach((line, i) => {
      if (test(line)) out.push(`${file}:${i + 1}  [${label}]  ${line.trim().slice(0, 160)}`)
    })
  }
}

function checkClient(out) {
  for (const f of tracked('client')) out.push(`${f}:0  [client]  still tracked`)
  scan(configSet(), (line) => CLIENT_MARKERS.some((m) => line.includes(m)), 'client', out)
}

function checkMoved(X, marker, out, withDocs) {
  for (const f of tracked(X)) out.push(`${f}:0  [${X}]  still tracked at the old path`)
  if (tracked(marker).length === 0) out.push(`${marker}:0  [${X}]  not tracked`)
  const patterns = oldPath(X)
  // A line that also names the new path names the old one on purpose: a git history window that
  // must span the move (SPEC F8), or a folder tree that annotates an entry with its full path.
  const test = (line) => !line.includes(`packages/${X}`) && patterns.some((re) => re.test(line))
  scan(configSet(), test, X, out)
  if (withDocs) scan(docsSet(), test, `${X} docs`, out)
}

const args = process.argv.slice(2)
const known = new Set(['--client', '--server', '--iphone', '--all'])
if (args.length === 0 || args.some((a) => !known.has(a))) {
  console.error(USAGE)
  process.exit(2)
}
const all = args.includes('--all')
const out = []
if (all || args.includes('--client')) checkClient(out)
if (all || args.includes('--server')) checkMoved('server', 'packages/server/package.json', out, all)
if (all || args.includes('--iphone')) checkMoved('iphone', 'packages/iphone/MakeReady.xcodeproj/project.pbxproj', out, all)

if (out.length) {
  console.log(out.join('\n'))
  console.log(`\n${out.length} old-layout reference(s)`)
  process.exit(1)
}
console.log('layout ok')
