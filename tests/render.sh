# Sourced by run.sh once Node is available.
reject 'Usage: node render.mjs' node "$root/render.mjs" "$temp/invalid-rate" 0x8 1 canvas
reject 'Usage: node render.mjs' node "$root/render.mjs" "$temp/invalid-count" 8 1e0 canvas

# Give this copy a missing Canvas entry even if a parent has node_modules.
isolated="$temp/isolated renderer"
mkdir "$isolated"
cp "$root/render.mjs" "$root/scene.js" "$isolated/"
printf '%s\n' '{"name":"@napi-rs/canvas","exports":"./missing.cjs"}' > "$isolated/package.json"
unavailable_canvas() {
    status=0
    NODE_PATH= TEST_CANVAS_IMPORT= node --no-global-search-paths "$isolated/render.mjs" "$isolated/frames" 8 1 canvas \
        >"$temp/missing-canvas.log" 2>&1 || status=$?
    if [ "$status" -ne 77 ] || ! grep -Fq "$1" "$temp/missing-canvas.log" || [ -e "$isolated/frames" ]; then
        cat "$temp/missing-canvas.log" >&2
        printf 'FAIL: expected exit 77 and "%s"\n' "$1" >&2
        exit 1
    fi
    pass "$1"
}
unavailable_canvas 'Cannot find @napi-rs/canvas'

cat > "$isolated/missing.cjs" <<'JS'
try {
  require(process.env.TEST_CANVAS_IMPORT || '@napi-rs/canvas-example');
} catch (cause) {
  throw new Error('Cannot find native binding.', { cause });
}
JS
unavailable_canvas 'Canvas is missing its native binary'
reject 'Cannot find native binding.' env TEST_CANVAS_IMPORT=./broken.cjs \
    node "$isolated/render.mjs" "$isolated/frames" 8 1 canvas
