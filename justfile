# Pass recipe arguments through as "$@" so paths with spaces stay intact.
set positional-arguments

bin := "./mediacat"

# Version stamped into the binary: the latest tag, plus commits since and -dirty for dev builds.
version := `git describe --tags --always --dirty 2>/dev/null || echo dev`

# The installed command is a symlink to the repo's binary, so every build updates it.
link := env_var("HOME") / ".local/bin/mediacat"

# Catalog to use; empty means mediacat's default (~/.local/share/mediacat/catalog.db).
# Override per run: just db=/tmp/mc-test.db scan /mnt/nfs/Stash
db := ""

dbflag := if db != "" { "--db " + db } else { "" }

# List recipes
default:
    @just --list --unsorted

# --- development ---

# Build ./mediacat with the git version and link it as ~/.local/bin/mediacat
build:
    go build -ldflags "-X main.version={{version}}" -o {{bin}} ./cmd/mediacat
    @mkdir -p "$(dirname {{link}})"
    @ln -sfn "{{justfile_directory()}}/mediacat" "{{link}}"
    @echo "mediacat {{version}} -> {{link}}"
    @just install-docs

# Install the man pages and the bash, zsh and fish completions under ~/.local (build runs it).
# zsh needs ~/.local/share/zsh/site-functions on fpath before compinit.
install-docs:
    #!/usr/bin/env bash
    set -euo pipefail
    data="${XDG_DATA_HOME:-$HOME/.local/share}"
    man1="$data/man/man1"
    bash_dir="$data/bash-completion/completions"
    zsh_dir="$data/zsh/site-functions"
    fish_dir="${XDG_CONFIG_HOME:-$HOME/.config}/fish/completions"
    mkdir -p "$man1" "$bash_dir" "$zsh_dir" "$fish_dir"
    rm -f "$man1"/mediacat.1 "$man1"/mediacat-*.1
    {{bin}} man "$man1" >/dev/null
    {{bin}} completion bash > "$bash_dir/mediacat"
    {{bin}} completion zsh > "$zsh_dir/_mediacat"
    {{bin}} completion fish > "$fish_dir/mediacat.fish"
    echo "man pages -> $man1; completions -> $bash_dir, $zsh_dir, $fish_dir"

# Same as build: the installed command is the symlink build maintains
install: build

# Print the version the next build will carry
version:
    @echo {{version}}

# Tag a release (patch, minor or major bump of the latest vX.Y.Z tag), push the branch and
# the tag to origin, then rebuild and relink. Needs a clean tree and an untagged HEAD.
release LEVEL:
    #!/usr/bin/env bash
    set -euo pipefail
    case "{{LEVEL}}" in patch|minor|major) ;; *) echo "usage: just release patch|minor|major" >&2; exit 1;; esac
    if [[ -n "$(git status --porcelain)" ]]; then echo "working tree is not clean; commit first" >&2; exit 1; fi
    if git describe --tags --exact-match HEAD >/dev/null 2>&1; then
        echo "HEAD is already tagged $(git describe --tags --exact-match HEAD)" >&2; exit 1
    fi
    last=$(git tag --list 'v[0-9]*.[0-9]*.[0-9]*' --sort=-v:refname | head -1)
    IFS=. read -r major minor patch <<< "${last#v}"
    major=${major:-0} minor=${minor:-0} patch=${patch:-0}
    case "{{LEVEL}}" in
        major) next="v$((major + 1)).0.0" ;;
        minor) next="v${major}.$((minor + 1)).0" ;;
        patch) next="v${major}.${minor}.$((patch + 1))" ;;
    esac
    git tag -a "$next" -m "mediacat $next"
    echo "tagged $next (was ${last:-none})"
    git push origin HEAD "refs/tags/$next"
    just build

# Run from source without building, e.g. just run dupes --help
run *ARGS:
    go run ./cmd/mediacat {{dbflag}} "$@"

# Run all checks (fmt, vet, test)
check: fmt-check vet test

# ~/.shell's test-progress shows the run live and keeps it (~/.local/state/test-progress);
# without it, the plain runner
tp := if path_exists(env_var("HOME") / ".shell/scripts/test-progress") == "true" { env_var("HOME") / ".shell/scripts/test-progress run --" } else { "" }

# Run tests (all packages, or pass packages/flags, e.g. just test ./internal/dupes -run Policy)
test *ARGS:
    {{ tp }} go test {{ if ARGS == "" { "./..." } else { "" } }} "$@"

# Run tests with the race detector
test-race *ARGS:
    go test -race {{ if ARGS == "" { "./..." } else { "" } }} "$@"

# Run tests verbosely, filtered by name, e.g. just test-one TestTrashAndUndo
test-one NAME:
    go test -v -run "$1" ./...

# Test coverage summary, with an HTML report in coverage.html
cover:
    go test -coverprofile=coverage.out ./...
    go tool cover -func=coverage.out | tail -1
    go tool cover -html=coverage.out -o coverage.html

# Run go vet
vet:
    go vet ./...

# Format code
fmt:
    gofmt -w .

# Check formatting without modifying
fmt-check:
    @test -z "$(gofmt -l .)" || (gofmt -l . && echo "run: just fmt" && exit 1)

# Tidy go.mod and go.sum
tidy:
    go mod tidy

# Remove build and coverage artifacts
clean:
    rm -f {{bin}} coverage.out coverage.html

# --- mediacat (builds first; pass any flags through) ---

# Dashboard: volumes, recent scans, staleness
dashboard: build
    {{bin}} {{dbflag}}

# Catalog media under a path, e.g. just scan /mnt/nfs/Stash --prune
scan *ARGS: build
    {{bin}} {{dbflag}} scan "$@"

# List cataloged media, e.g. just list . --type video --min-res 1080p --sort size --desc
list *ARGS: build
    {{bin}} {{dbflag}} list "$@"

# Show all metadata for one file
info FILE *ARGS: build
    {{bin}} {{dbflag}} info "$@"

#   --review   interactive selector: pick the copy to keep and trash/move/delete the rest per group
#   --similar  perceptual matches (re-encodes, resizes, upscales) instead of byte-identical copies;
#              optional level: --similar=exact|high|medium|low or 0-32 (default high)
#   e.g. just dupes /mnt/nfs/Stash --similar --review
# Find duplicates (dry run unless --execute), e.g. just dupes /mnt/nfs/Stash --trash
dupes *ARGS: build
    {{bin}} {{dbflag}} dupes "$@"

# Review duplicates interactively: pick the copy to keep and trash/move/delete per group
review *ARGS: build
    {{bin}} {{dbflag}} dupes "$@" --review

# Find similar videos and images (re-encodes, resizes, upscales), e.g. just similar /mnt/nfs/Stash --review
similar *ARGS: build
    {{bin}} {{dbflag}} dupes --similar "$@"

# Check media for corruption (quick; --full decodes everything), e.g. just check /mnt/nfs/Stash
check-media *ARGS: build
    {{bin}} {{dbflag}} check "$@"

# Show the trash on a path's drive; --empty to purge what mediacat put there
trash *ARGS: build
    {{bin}} {{dbflag}} trash "$@"

# List past trash/move/delete batches, or the files in one batch
history *ARGS: build
    {{bin}} {{dbflag}} history "$@"

# Restore a trash or move batch
undo BATCH *ARGS: build
    {{bin}} {{dbflag}} undo "$@"

# Any mediacat command, e.g. just mc --help
mc *ARGS: build
    {{bin}} {{dbflag}} "$@"
