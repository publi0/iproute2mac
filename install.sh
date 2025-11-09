#!/bin/bash

#
# iproute2mac installation script
# This script installs iproute2mac commands to ~/.local/bin
#

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Get script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC_DIR="$SCRIPT_DIR/src"
INSTALL_DIR="$HOME/.local/bin"

# Functions
print_success() {
    echo -e "${GREEN}✓${NC} $1"
}

print_error() {
    echo -e "${RED}✗${NC} $1"
}

print_info() {
    echo -e "${BLUE}ℹ${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}⚠${NC} $1"
}

print_header() {
    echo ""
    echo -e "${BLUE}============================================${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}============================================${NC}"
    echo ""
}

# Check if source files exist
check_sources() {
    local missing=0
    for cmd in ip bridge ss; do
        if [[ ! -f "$SRC_DIR/${cmd}.py" ]]; then
            print_error "Source file not found: $SRC_DIR/${cmd}.py"
            missing=1
        fi
    done
    return $missing
}

# Create installation directory
create_install_dir() {
    if [[ ! -d "$INSTALL_DIR" ]]; then
        print_info "Creating directory: $INSTALL_DIR"
        mkdir -p "$INSTALL_DIR"
        print_success "Directory created"
    else
        print_info "Directory already exists: $INSTALL_DIR"
    fi
}

# Install a single command
install_command() {
    local cmd=$1
    local src="$SRC_DIR/${cmd}.py"
    local dest="$INSTALL_DIR/$cmd"

    # Remove old symlink if exists
    if [[ -L "$dest" ]]; then
        rm "$dest"
    elif [[ -f "$dest" ]]; then
        print_warning "File exists and is not a symlink: $dest"
        read -p "Overwrite? (y/N) " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            print_info "Skipping $cmd"
            return 0
        fi
        rm "$dest"
    fi

    # Create symlink
    ln -s "$src" "$dest"
    chmod +x "$dest"
    print_success "Installed: $cmd"
}

# Check if directory is in PATH
check_path() {
    if [[ ":$PATH:" != *":$INSTALL_DIR:"* ]]; then
        print_warning "$INSTALL_DIR is not in your PATH"
        echo ""
        print_info "Add the following line to your shell configuration file:"
        echo ""
        echo "  export PATH=\"$INSTALL_DIR:\$PATH\""
        echo ""
        print_info "Shell configuration files:"
        echo "  - Bash: ~/.bashrc or ~/.bash_profile"
        echo "  - Zsh:  ~/.zshrc"
        echo "  - Fish: ~/.config/fish/config.fish"
        echo ""
        return 1
    else
        print_success "$INSTALL_DIR is in your PATH"
        return 0
    fi
}

# Check for Homebrew installation
check_homebrew() {
    if command -v brew >/dev/null 2>&1; then
        if brew list iproute2mac >/dev/null 2>&1; then
            print_warning "Homebrew version of iproute2mac is installed"
            echo ""
            print_info "The Homebrew version will be overridden if ~/.local/bin comes first in PATH"
            print_info "To uninstall the Homebrew version, run: brew uninstall iproute2mac"
            echo ""
            return 1
        fi
    fi
    return 0
}

# Test installation
test_installation() {
    print_info "Testing installation..."

    # Clear shell hash table
    hash -r 2>/dev/null || true

    local failed=0
    for cmd in ip bridge ss; do
        if command -v "$cmd" >/dev/null 2>&1; then
            local cmd_path=$(command -v "$cmd")
            if [[ "$cmd_path" == "$INSTALL_DIR/$cmd" ]]; then
                print_success "$cmd: $cmd_path"
            else
                print_warning "$cmd: $cmd_path (not using local version)"
                failed=1
            fi
        else
            print_error "$cmd: not found in PATH"
            failed=1
        fi
    done

    return $failed
}

# Uninstall function
uninstall() {
    print_header "Uninstalling iproute2mac"

    local removed=0
    for cmd in ip bridge ss; do
        local dest="$INSTALL_DIR/$cmd"
        if [[ -L "$dest" ]] && [[ "$(readlink "$dest")" == "$SRC_DIR/${cmd}.py" ]]; then
            rm "$dest"
            print_success "Removed: $cmd"
            removed=$((removed + 1))
        fi
    done

    if [[ $removed -eq 0 ]]; then
        print_info "No iproute2mac commands found in $INSTALL_DIR"
    else
        print_success "Uninstalled $removed command(s)"
    fi

    echo ""
    exit 0
}

# Show usage
show_usage() {
    cat << EOF
Usage: $0 [OPTIONS]

Install iproute2mac commands to ~/.local/bin

OPTIONS:
    -h, --help       Show this help message
    -u, --uninstall  Uninstall iproute2mac commands
    -d, --dir DIR    Install to custom directory (default: ~/.local/bin)

EXAMPLES:
    $0                          # Install to ~/.local/bin
    $0 --dir /usr/local/bin     # Install to /usr/local/bin
    $0 --uninstall              # Uninstall

FEATURES:
    ✓ Installs: ip, bridge, ss
    ✓ Creates symlinks (easy to update)
    ✓ Colors enabled by default
    ✓ State filters: ip addr show up/down

EOF
    exit 0
}

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        -h|--help)
            show_usage
            ;;
        -u|--uninstall)
            uninstall
            ;;
        -d|--dir)
            INSTALL_DIR="$2"
            shift 2
            ;;
        *)
            print_error "Unknown option: $1"
            echo "Use --help for usage information"
            exit 1
            ;;
    esac
done

# Main installation
main() {
    print_header "iproute2mac Installation"

    print_info "Source directory: $SRC_DIR"
    print_info "Install directory: $INSTALL_DIR"
    echo ""

    # Check sources
    if ! check_sources; then
        print_error "Installation failed: missing source files"
        exit 1
    fi
    print_success "Source files found"
    echo ""

    # Check for Homebrew installation
    check_homebrew || true

    # Create installation directory
    create_install_dir
    echo ""

    # Install commands
    print_info "Installing commands..."
    for cmd in ip bridge ss; do
        install_command "$cmd"
    done
    echo ""

    # Check PATH
    print_info "Checking PATH..."
    local path_ok=0
    check_path || path_ok=$?
    echo ""

    # Test installation
    if ! test_installation; then
        if [[ $path_ok -ne 0 ]]; then
            print_warning "Commands installed but not in PATH"
            echo ""
            print_info "After adding $INSTALL_DIR to PATH, run:"
            echo "  source ~/.bashrc  # or ~/.zshrc"
            echo "  hash -r"
        fi
    fi
    echo ""

    # Success message
    print_header "Installation Complete!"

    echo "Commands installed:"
    echo "  • ip      - Network interface configuration"
    echo "  • bridge  - Bridge configuration"
    echo "  • ss      - Socket statistics"
    echo ""

    echo "New features:"
    echo "  • ${GREEN}Colors enabled by default${NC}"
    echo "  • ${GREEN}State filters: ip addr show up/down${NC}"
    echo ""

    if [[ $path_ok -eq 0 ]]; then
        echo "Try it now:"
        echo "  ${BLUE}ip addr show up${NC}"
        echo "  ${BLUE}ip link show down${NC}"
        echo "  ${BLUE}ip -j addr show${NC}"
    else
        echo "After configuring PATH, try:"
        echo "  ${BLUE}ip addr show up${NC}"
        echo "  ${BLUE}ip link show down${NC}"
    fi
    echo ""
}

# Run main
main
