#!/bin/sh
set -eu
xcrun swift-format lint --strict -r Room App Share ShareCore Tests Package.swift
swift test
sh Checks/verify-assets.sh
