#!/bin/bash
# Portable toolchain setup for Linux 7.3.11 builds (supports bundled clang-r584948c + rustup/bindgen or system /usr/lib/llvm-22)
_TROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
_CLANG_DIR=""
for _d in "$_TROOT/toolchain/clang-r584948c" /usr/lib/llvm-22; do
	if [ -x "$_d/bin/clang" ]; then
		_CLANG_DIR="$_d"
		break
	fi
done
if [ -n "$_CLANG_DIR" ]; then
	export LIBCLANG_PATH="${LIBCLANG_PATH:-$_CLANG_DIR/lib}"
	_EXTRA_PATH="$_CLANG_DIR/bin"
else
	_EXTRA_PATH=""
fi
[ -d "$_TROOT/toolchain/host-tools/bin" ] && _EXTRA_PATH="${_EXTRA_PATH:+$_EXTRA_PATH:}$_TROOT/toolchain/host-tools/bin"
if [ -d "$_TROOT/toolchain/rustup" ] && [ -d "$_TROOT/toolchain/cargo/bin" ]; then
	export RUSTUP_HOME="${RUSTUP_HOME:-$_TROOT/toolchain/rustup}"
	export CARGO_HOME="${CARGO_HOME:-$_TROOT/toolchain/cargo}"
	_EXTRA_PATH="${_EXTRA_PATH:+$_EXTRA_PATH:}$_TROOT/toolchain/cargo/bin"
	if [ -z "${RUSTUP_TOOLCHAIN:-}" ]; then
		if [ -d "$RUSTUP_HOME/toolchains/1.98.1-x86_64-unknown-linux-gnu" ]; then
			export RUSTUP_TOOLCHAIN=1.98.1
		elif [ -d "$RUSTUP_HOME/toolchains/1.91.1-x86_64-unknown-linux-gnu" ]; then
			export RUSTUP_TOOLCHAIN=1.91.1
		fi
	fi
fi
export PATH="${_EXTRA_PATH:+$_EXTRA_PATH:}/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"
export LC_ALL=C.UTF-8
