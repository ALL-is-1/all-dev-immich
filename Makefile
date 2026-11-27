# Makefile — all-dev-immich (stack: npm). `make` / `make help` lists the targets.
# Installs are STRICT (never --devmode: it hides exactly the confinement bugs we must catch).

.PHONY: help build build-lxd clean rebuild install uninstall connections start stop restart \
        status logs lint verify check

SNAP_NAME := all-dev-immich
SNAP_FILE  = $(firstword $(wildcard $(SNAP_NAME)_*.snap))
SCRIPTS   := $(filter-out %.gitkeep,$(wildcard src/bin/* src/scripts/*)) snap/hooks/install snap/hooks/configure

.DEFAULT_GOAL := help

##@ Help
help: ## Show this help
	@awk 'BEGIN {FS = ":.*##"; printf "Usage: make <target>\n"} \
		/^[a-zA-Z_0-9-]+:.*?##/ { printf "  %-14s %s\n", $$1, $$2 } \
		/^##@/ { printf "\n%s\n", substr($$0, 5) }' $(MAKEFILE_LIST)

##@ Build
build: ## Build the snap on this host (destructive mode)
	sudo snapcraft pack --destructive-mode --verbose

build-lxd: ## Build in an LXD container
	snapcraft --use-lxd

clean: ## Remove build artifacts
	sudo snapcraft clean --destructive-mode || true
	rm -rf parts stage prime .craft $(SNAP_NAME)_*.snap

rebuild: clean build ## Clean, then build

##@ Install
install: ## Install the built .snap (strict, unsigned)
	@test -n "$(SNAP_FILE)" || { echo "no $(SNAP_NAME)_*.snap — run make build"; exit 1; }
	sudo snap install --dangerous ./$(SNAP_FILE)

uninstall: ## Remove the snap
	sudo snap remove $(SNAP_NAME) || true

connections: ## Show plugs/slots and what is connected
	snap connections $(SNAP_NAME)

##@ Service
start: ## Start the daemon
	sudo snap start $(SNAP_NAME)

stop: ## Stop the daemon
	sudo snap stop $(SNAP_NAME)

restart: ## Restart the daemon
	sudo snap restart $(SNAP_NAME)

status: ## Service state + current config
	snap services $(SNAP_NAME)
	sudo snap get $(SNAP_NAME)

logs: ## Last 100 log lines
	sudo snap logs -n 100 $(SNAP_NAME)

##@ Quality
lint: ## shellcheck the wrappers, CLIs and hooks
	shellcheck -x $(SCRIPTS)

verify: ## forge pre-flight lint of the recipe + layout
	forge verify $(SNAP_NAME)

check: lint verify ## lint + verify
