.PHONY: fix1 fix2 verify check bump revert-fix2 rollback-fix1
fix1:
	tap/install-tap.sh
fix2:
	fix2-vscode-shell/apply.sh
verify:
	LAN_HOST=$(LAN_HOST) fix1-local-network/verify.sh
	fix2-vscode-shell/repro.sh
check: verify
	@core=$$(curl -fsSL https://raw.githubusercontent.com/Homebrew/homebrew-core/HEAD/Formula/t/tmux.rb | grep -m1 '^  url ' | sed 's/.*tmux-\(.*\)\.tar\.gz.*/\1/'); \
	tap=$$(grep -m1 '^  url ' tap/Formula/tmux-localnet.rb | sed 's/.*tmux-\(.*\)\.tar\.gz.*/\1/'); \
	if [ "$$core" != "$$tap" ]; then echo "WARNING: upstream tmux $$core is newer than tap $$tap - run make bump"; else echo "tap is current ($$tap)"; fi
bump:
	tap/bump.sh
revert-fix2:
	fix2-vscode-shell/apply.sh --revert
rollback-fix1:
	tap/install-tap.sh --rollback
