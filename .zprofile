# Some system profiles (including Alpine's) reset PATH after .zshenv.
path=("$HOME/.local/bin" "${path[@]}")
