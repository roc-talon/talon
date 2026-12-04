# ~/.profile (as the /etc/skel file of Ubuntu, without the part for ~/.local/bin)
if [ -n "$BASH_VERSION" ]; then
    if [ -f "$HOME/.bashrc" ]; then
        . "$HOME/.bashrc"
    fi
fi
