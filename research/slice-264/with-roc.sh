# PRE for repro.sh: put a roc on PATH (control run). Needs ROC_BIN=<path to a roc>.
/usr/bin/ln -sf "${ROC_BIN:?}" "$R/bin/roc"
