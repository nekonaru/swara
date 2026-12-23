#!/bin/sh
# One-time local setup for building Swara from source.
#
# Some third-party plugins ship a build.gradle without a 'namespace',
# which newer Android Gradle Plugin versions refuse to configure. The
# committed init script in android/gradle-init/ injects the missing
# namespace and aligns compileSdk and Java 17 with the app. CI copies
# the same file before every build; run this once on a new machine.
set -eu

script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
root_dir=$(dirname -- "$script_dir")

mkdir -p "$HOME/.gradle/init.d"
cp "$root_dir/android/gradle-init/fix-namespace.gradle" "$HOME/.gradle/init.d/"
echo "Installed fix-namespace.gradle into $HOME/.gradle/init.d/"
