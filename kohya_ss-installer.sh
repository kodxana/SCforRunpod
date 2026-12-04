#!/bin/bash
set -euo pipefail

kohya_url=https://github.com/bmaltais/kohya_ss.git
kohya_revision=45088f04af78e11cec5407ff4652ea3ed2c14422
uv_version=0.13.12

work_dir="$(pwd -P)"
kohya_dir="$work_dir/kohya_ss"
launcher="$work_dir/kohya_launcher.sh"

if [[ ! -e "$kohya_dir" ]]; then
  git clone --no-checkout "$kohya_url" "$kohya_dir"
  git -C "$kohya_dir" checkout --detach "$kohya_revision"
elif [[ "$(git -C "$kohya_dir" rev-parse --show-toplevel 2>/dev/null)" != "$kohya_dir" ||
        "$(git -C "$kohya_dir" rev-parse HEAD 2>/dev/null)" != "$kohya_revision" ]]; then
  printf 'Existing Kohya checkout at %s. Run this installer from a new directory to keep it intact.\n' "$kohya_dir" >&2
  exit 1
fi

git -C "$kohya_dir" submodule update --init --recursive

# Install the locked dependencies in Kohya's own environment.
temp_dir="$(mktemp -d "$work_dir/.kohya-install.XXXXXX")"
trap 'rm -rf -- "$temp_dir"' EXIT
curl -fsSL "https://astral.sh/uv/$uv_version/install.sh" -o "$temp_dir/install-uv.sh"
UV_UNMANAGED_INSTALL="$temp_dir/bin" sh "$temp_dir/install-uv.sh"

cd "$kohya_dir"
gui_python="$kohya_dir/.venv/bin/python"
UV_PROJECT_ENVIRONMENT="$kohya_dir/.venv" \
  "$temp_dir/bin/uv" sync --locked --no-dev --python 3.11
"$gui_python" -c 'import gradio; print("Gradio", gradio.__version__)'

# The launcher uses the same interpreter that passed the import check.
{
  printf '#!/bin/bash\nset -e\n'
  printf 'cd -- %q\n' "$kohya_dir"
  printf 'exec %q kohya_gui.py --noverify "$@"\n' "$gui_python"
} > "$temp_dir/kohya_launcher.sh"
chmod +x "$temp_dir/kohya_launcher.sh"
mv -f -- "$temp_dir/kohya_launcher.sh" "$launcher"

printf 'Kohya SS has been installed. Launch it with %s\n' "$launcher"
printf 'To configure Accelerate for training, run %q config\n' "$kohya_dir/.venv/bin/accelerate"
