# --- Homebrew ---
eval "$(/opt/homebrew/bin/brew shellenv)"

# --- Python (system installer) ---
PATH="/Library/Frameworks/Python.framework/Versions/3.13/bin:${PATH}"
export PATH

# Hermes Agent — ensure ~/.local/bin is on PATH
export PATH="$HOME/.local/bin:$PATH"
