"""Instantiates the base and patched xcode_configure repository rules side by side."""

load("//bench:base.bzl", base_rule = "xcode_autoconf")
load("//bench:patched.bzl", patched_rule = "xcode_autoconf")

def _impl(_mctx):
    base_rule(name = "xc_base", xcode_locator = "@@//bench:xcode_locator.m")
    patched_rule(name = "xc_patched", xcode_locator = "@@//bench:xcode_locator.m")

ext = module_extension(implementation = _impl)
