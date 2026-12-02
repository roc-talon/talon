# ~/.bashrc (as Ubuntu: it returns at once when the shell is not interactive)
case $- in
    *i*) ;;
      *) return;;
esac
alias ll='ls -l'
