# Fix tmux annoyances in macos

first issue:

macos keeps blocking python scripts from using SSH if they run in tmux. If they run outside of tmux, its ok. Really dumb stuff if you're doing python things. 

defined by this article

https://colosieve.com/posts/fixing-tmux-local-network-privacy-macos/

second issue:

because of how tmux launches in zsh, it throws an error in vscode:

Unable to resolve your shell environment: Unexpected exit code from spawned shell (code 1, signal null)
