#!/usr/bin/env bash
# Render every .puml under a directory to SVG, detecting whichever PlantUML
# install is available: PATH binary -> local plantuml.jar -> Docker image.
#
# Usage: bash render.sh [target-dir]   (default: docs/uml)
set -euo pipefail

TARGET="${1:-docs/uml}"

if [[ ! -d "$TARGET" ]]; then
  echo "error: directory not found: $TARGET" >&2
  exit 1
fi

# Collect .puml files, excluding the shared theme include (it is not standalone).
mapfile -t FILES < <(find "$TARGET" -name '*.puml' ! -name '_*.puml' | sort)
if [[ ${#FILES[@]} -eq 0 ]]; then
  echo "no .puml files to render under $TARGET" >&2
  exit 0
fi

render() { :; }  # placeholder, redefined once a backend is chosen

if command -v plantuml >/dev/null 2>&1; then
  echo "Using plantuml on PATH."
  render() { plantuml -tsvg "$@"; }
elif [[ -f plantuml.jar ]] && command -v java >/dev/null 2>&1; then
  echo "Using ./plantuml.jar via java."
  render() { java -jar plantuml.jar -tsvg "$@"; }
elif command -v docker >/dev/null 2>&1; then
  echo "Using docker plantuml/plantuml image."
  render() { docker run --rm -v "$PWD":/work -w /work plantuml/plantuml -tsvg "$@"; }
else
  cat >&2 <<'EOF'
PlantUML is not installed, so rendering was skipped. The .puml sources are
ready to use. To render:

  macOS:   brew install plantuml
  Debian:  sudo apt-get install -y plantuml      # pulls in Java + Graphviz
  jar:     download plantuml.jar (needs Java + Graphviz) into this directory
  docker:  docker run --rm -v "$PWD":/work -w /work plantuml/plantuml -tsvg <file>

Then re-run:  bash render.sh "$TARGET"
EOF
  exit 1
fi

echo "Rendering ${#FILES[@]} diagram(s) to SVG..."
render "${FILES[@]}"
echo "Done. SVGs written next to their .puml sources under $TARGET."
